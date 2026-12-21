[CmdletBinding()]
param(
    [string]$TargetServer = 'localhost',
    [int]$TargetPort = 5432,
    [string]$TargetDatabase = 'familyfirst',
    [string]$TargetUser = 'postgres',
    [string]$Psql = 'C:\Program Files\PostgreSQL\18\bin\psql.exe',
    [switch]$TimestampPrecisionOnly
)

$ErrorActionPreference = 'Stop'
$culture = [Globalization.CultureInfo]::InvariantCulture
$utf8 = [Text.UTF8Encoding]::new($false, $true)

function Identifier([string]$name, [string]$quote = '"') {
    if ($quote -eq '[') { return '[' + $name.Replace(']', ']]') + ']' }
    if ($utf8.GetByteCount($name) -gt 63) {
        $hasher = [Security.Cryptography.SHA256]::Create()
        try { $suffix = [BitConverter]::ToString($hasher.ComputeHash($utf8.GetBytes($name))).Replace('-', '').Substring(0, 12) }
        finally { $hasher.Dispose() }
        while ($utf8.GetByteCount($name) -gt 50) { $name = $name.Substring(0, $name.Length - 1) }
        $name += '_' + $suffix
    }
    '"' + $name.Replace('"', '""') + '"'
}

function Literal([string]$value) { "'" + $value.Replace("'", "''") + "'" }

function Read-Source([string]$sql) {
    $command = $source.CreateCommand()
    $command.Transaction = $snapshot
    $command.CommandText = $sql
    $reader = $command.ExecuteReader()
    try {
        while ($reader.Read()) {
            $row = [ordered]@{}
            for ($index = 0; $index -lt $reader.FieldCount; $index++) {
                $row[$reader.GetName($index)] = $reader.GetValue($index)
            }
            [pscustomobject]$row
        }
    } finally {
        $reader.Dispose()
        $command.Dispose()
    }
}

function PgType($column) {
    switch ($column.TypeName) {
        'uniqueidentifier' { 'uuid' }
        'datetime2' { 'timestamptz' }
        'nvarchar' {
            if ($column.max_length -eq -1) { 'text' }
            else { 'varchar(' + ($column.max_length / 2) + ')' }
        }
        'bit' { 'boolean' }
        'timestamp' { 'bytea' }
        'binary' { 'bytea' }
        'int' { 'integer' }
        'bigint' { 'bigint' }
        'money' { 'numeric(19,4)' }
        'decimal' { 'numeric(' + $column.precision + ',' + $column.scale + ')' }
        default { throw "Unsupported SQL Server type: $($column.TypeName)" }
    }
}

function PgExpression([string]$expression, $columns) {
    $expression = $expression -replace '\[([^\]]+)\]', '"$1"' -creplace "\bN'", "'"
    $expression = $expression -replace 'CONVERT\("datetime2",\s*(''[^'']+'')\)', '($1::timestamp AT TIME ZONE ''UTC'')'
    $expression = $expression -replace '\b(?:getdate|getutcdate)\(\)', 'statement_timestamp()'
    $expression = $expression -replace '\bnewid\(\)', 'gen_random_uuid()'
    $expression = $expression -replace '\bisjson\(("[^"]+")\)\s*=\s*\(1\)', '($1 IS JSON ARRAY OR $1 IS JSON OBJECT)'
    $expression = $expression -replace '\blen\(("[^"]+")\)', 'length(rtrim($1))'
    foreach ($column in $columns | Where-Object TypeName -eq 'bit') {
        $pattern = [regex]::Escape((Identifier $column.ColumnName)) + '\s*=\s*\(([01])\)'
        $expression = [regex]::Replace($expression, $pattern, {
            param($match)
            $match.Value -replace '\([01]\)$', $(if ($match.Groups[1].Value -eq '1') { 'true' } else { 'false' })
        })
    }
    $expression
}

function PgValue($value, $column) {
    if ($value -is [DBNull]) { $raw = 'NULL' }
    elseif ($value -is [byte[]]) { $raw = "decode('" + [BitConverter]::ToString($value).Replace('-', '') + "', 'hex')" }
    elseif ($value -is [datetime]) { $raw = Literal ($value.ToString('yyyy-MM-dd HH:mm:ss.fffffff', $culture) + '+00') }
    elseif ($value -is [bool]) { $raw = if ($value) { 'true' } else { 'false' } }
    elseif ($value -is [string] -or $value -is [guid]) { $raw = Literal ([string]$value) }
    else { $raw = [Convert]::ToString($value, $culture) }
    "($raw)::$($column.PgType)"
}

function TargetTable([string]$name) {
    if ($name -ceq 'tblTeacherFeedback') { return 'dbo."tblTeacherFeedbackData"' }
    'dbo.' + (Identifier $name)
}

$settings = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '../../../FamilyFirst.API/appsettings.json') | ConvertFrom-Json
$source = [Data.SqlClient.SqlConnection]::new($settings.ConnectionStrings.SqlServer)
$source.Open()
$snapshot = $source.BeginTransaction([Data.IsolationLevel]::Serializable)
$ddl = [Collections.Generic.List[string]]::new()
$data = [Collections.Generic.List[string]]::new()
$constraints = [Collections.Generic.List[string]]::new()
$verification = [Collections.Generic.List[string]]::new()
$timestampValues = [Collections.Generic.List[string]]::new()
$timestampChecks = [Collections.Generic.List[string]]::new()
$rowCount = 0

try {
    $tables = @(Read-Source 'SELECT object_id, name FROM sys.tables WHERE is_ms_shipped = 0 AND schema_id = SCHEMA_ID(''dbo'') ORDER BY name')
    if (-not $tables.Count) { throw 'Source has no application tables.' }
    $otherTables = Read-Source 'SELECT COUNT(*) AS Total FROM sys.tables WHERE is_ms_shipped = 0 AND schema_id <> SCHEMA_ID(''dbo'')'
    if ($otherTables.Total) { throw 'Source includes additional application schemas.' }

    $ddl.Add('CREATE SCHEMA dbo;')
    $ddl.Add("CREATE COLLATION dbo.case_insensitive (provider = icu, locale = 'und-u-ks-level2', deterministic = false);")
    $ddl.Add('CREATE SEQUENCE dbo.rowversion_sequence AS bigint;')
    $ddl.Add("CREATE FUNCTION dbo.set_child_rowversion() RETURNS trigger LANGUAGE plpgsql AS `$rowversion`$ BEGIN NEW." + '"RowVersion"' + " := int8send(nextval('dbo.rowversion_sequence')); RETURN NEW; END; `$rowversion`$;")

    foreach ($table in $tables) {
        $target = TargetTable $table.name
        $columns = @(Read-Source @"
SELECT c.column_id, c.name AS ColumnName, TYPE_NAME(c.user_type_id) AS TypeName,
       c.max_length, c.precision, c.scale, c.is_nullable, c.is_identity,
       c.is_computed, d.definition AS DefaultExpression,
       CONVERT(bigint, i.seed_value) AS Seed, CONVERT(bigint, i.increment_value) AS Increment,
       CONVERT(bigint, i.last_value) AS LastValue
FROM sys.columns c
LEFT JOIN sys.default_constraints d ON d.object_id = c.default_object_id
LEFT JOIN sys.identity_columns i ON i.object_id = c.object_id AND i.column_id = c.column_id
WHERE c.object_id = $($table.object_id)
ORDER BY c.column_id
"@)
        foreach ($column in $columns) {
            $column | Add-Member -NotePropertyName PgType -NotePropertyValue (PgType $column)
        }
        $definitions = foreach ($column in $columns) {
            $name = Identifier $column.ColumnName
            $definition = "$name $($column.PgType)"
            if ($column.TypeName -eq 'nvarchar') { $definition += ' COLLATE dbo.case_insensitive' }
            if ($column.is_identity) {
                $definition += " GENERATED ALWAYS AS IDENTITY (START WITH $($column.Seed) INCREMENT BY $($column.Increment))"
                if ($column.LastValue -isnot [DBNull]) {
                    $identityName = 'pg_get_serial_sequence(' + (Literal $target) + ', ' + (Literal $column.ColumnName) + ')'
                    $constraints.Add("SELECT setval($identityName, $($column.LastValue), true);")
                }
            }
            elseif ($column.is_computed) {
                if ($table.name -ceq 'tblTeacherFeedback' -and $column.ColumnName -ceq 'IsEditable') { continue }
                if ($table.name -cne 'tblChildProfile' -or $column.ColumnName -cne 'AgeYears') {
                    throw "Unmapped computed column: $($table.name).$($column.ColumnName)"
                }
                $years = 'extract(year from "DateCreated" AT TIME ZONE ''UTC'')::int - extract(year from "DateOfBirth" AT TIME ZONE ''UTC'')::int'
                $birth = '("DateOfBirth" AT TIME ZONE ''UTC'')'
                $created = '("DateCreated" AT TIME ZONE ''UTC'')::date'
                $definition += " GENERATED ALWAYS AS (($years) - CASE WHEN ($birth + make_interval(years => ($years))) > $created THEN 1 ELSE 0 END) STORED"
            }
            elseif ($column.DefaultExpression -isnot [DBNull]) {
                $default = PgExpression $column.DefaultExpression $columns
                if ($column.TypeName -eq 'bit') { $default = if ($default -match '1') { 'true' } else { 'false' } }
                $definition += " DEFAULT $default"
            }
            if (-not $column.is_nullable -and -not $column.is_identity) { $definition += ' NOT NULL' }
            if ($column.TypeName -in 'binary', 'timestamp') { $definition += " CHECK (octet_length($name) = $($column.max_length))" }
            $definition
        }
        $ddl.Add("CREATE TABLE $target (" + ($definitions -join ",`n    ") + ');')
        if ($table.name -ceq 'tblTeacherFeedback') {
            $viewColumns = foreach ($column in $columns) {
                if ($column.ColumnName -ceq 'IsEditable') {
                    'extract(epoch FROM (date_trunc(''hour'', (statement_timestamp() AT TIME ZONE ''UTC''))' +
                    ' - date_trunc(''hour'', f."DateCreated" AT TIME ZONE ''UTC''))) < 86400 AS "IsEditable"'
                } else { 'f.' + (Identifier $column.ColumnName) }
            }
            $constraints.Add('CREATE VIEW dbo."tblTeacherFeedback" AS SELECT ' +
                ($viewColumns -join ",`n    ") + ' FROM dbo."tblTeacherFeedbackData" f;')
        }

        $plainColumns = @($columns | Where-Object { -not $_.is_computed })
        $columnNames = ($plainColumns | ForEach-Object { Identifier $_.ColumnName }) -join ', '
        $selectNames = ($plainColumns | ForEach-Object { Identifier $_.ColumnName '[' }) -join ', '
        $sourceTable = '[dbo].' + (Identifier $table.name '[')
        $rows = @(Read-Source "SELECT $selectNames FROM $sourceTable WITH (HOLDLOCK)")
        $rowCount += $rows.Count
        $identity = @($plainColumns | Where-Object is_identity)
        if ($identity.Count -ne 1) { throw "Expected one identity column for $($table.name)." }
        $identityName = $identity[0].ColumnName
        foreach ($column in $plainColumns | Where-Object TypeName -eq 'datetime2') {
            $tableLiteral = Literal $table.name
            $columnLiteral = Literal $column.ColumnName
            $hasPreciseTimestamps = $false
            foreach ($row in $rows) {
                $value = $row.($column.ColumnName)
                if ($value -isnot [datetime] -or $value.Ticks % 10 -eq 0) { continue }
                $hasPreciseTimestamps = $true
                $original = Literal ($value.ToString("yyyy-MM-dd'T'HH:mm:ss.fffffff", $culture))
                $timestampValues.Add("($tableLiteral, $($row.$identityName), $columnLiteral, $original)")
            }
            if ($hasPreciseTimestamps) {
                $idColumn = Identifier $identityName
                $dateColumn = Identifier $column.ColumnName
                $timestampChecks.Add('DO $verify$ BEGIN IF EXISTS (' +
                    'SELECT FROM migration.source_timestamp_precision AS s LEFT JOIN ' + $target + ' AS t' +
                    " ON t.$idColumn = s.source_row_id WHERE s.source_table = $tableLiteral AND s.source_column = $columnLiteral" +
                    " AND t.$dateColumn IS DISTINCT FROM (s.original_utc_value || '+00')::timestamptz" +
                    ') THEN RAISE EXCEPTION ' + (Literal "Source timestamp does not match $target.$dateColumn") + '; END IF; END; $verify$;')
            }
        }
        if ($TimestampPrecisionOnly) { continue }
        if ($rows.Count) {
            $hasIdentity = @($plainColumns | Where-Object is_identity).Count -gt 0
            $override = if ($hasIdentity) { ' OVERRIDING SYSTEM VALUE' } else { '' }
            $values = foreach ($row in $rows) {
                '(' + (($plainColumns | ForEach-Object { PgValue $row.($_.ColumnName) $_ }) -join ', ') + ')'
            }
            $typedRows = $values -join ",`n"
            $data.Add("INSERT INTO $target ($columnNames)$override VALUES`n$typedRows;")
            $verification.Add('DO $verify$ BEGIN IF EXISTS (' +
                "WITH expected($columnNames) AS (VALUES $typedRows), " +
                "wanted AS (SELECT ROW($columnNames)::text COLLATE `"C`" AS row_text FROM expected), " +
                "actual AS (SELECT ROW($columnNames)::text COLLATE `"C`" AS row_text FROM $target) " +
                '(SELECT row_text FROM wanted EXCEPT ALL SELECT row_text FROM actual) UNION ALL ' +
                '(SELECT row_text FROM actual EXCEPT ALL SELECT row_text FROM wanted)) THEN RAISE EXCEPTION ' +
                (Literal "Row data mismatch for $target") + '; END IF; END; $verify$;')
        } else {
            $verification.Add('DO $verify$ BEGIN IF EXISTS (SELECT 1 FROM ' + $target + ') THEN RAISE EXCEPTION ' +
                (Literal "Unexpected rows for $target") + '; END IF; END; $verify$;')
        }

        $indexes = @(Read-Source @"
SELECT i.index_id, i.name AS IndexName, i.is_primary_key, i.is_unique_constraint, i.is_unique, i.filter_definition,
       c.name AS ColumnName, x.key_ordinal, x.is_descending_key, x.is_included_column
FROM sys.indexes i
JOIN sys.index_columns x ON x.object_id = i.object_id AND x.index_id = i.index_id
JOIN sys.columns c ON c.object_id = x.object_id AND c.column_id = x.column_id
WHERE i.object_id = $($table.object_id) AND i.type IN (1, 2) AND i.is_disabled = 0
ORDER BY i.index_id, x.key_ordinal, x.index_column_id
"@)
        foreach ($index in $indexes | Group-Object index_id) {
            $first = $index.Group[0]
            $name = Identifier $first.IndexName
            $keys = @($index.Group | Where-Object { $_.key_ordinal -gt 0 })
            if ($first.is_primary_key -or $first.is_unique_constraint) {
                $kind = if ($first.is_primary_key) { 'PRIMARY KEY' } else { 'UNIQUE NULLS NOT DISTINCT' }
                $keyNames = ($keys | ForEach-Object { Identifier $_.ColumnName }) -join ', '
                $constraints.Add("ALTER TABLE $target ADD CONSTRAINT $name $kind ($keyNames);")
            } else {
                $kind = if ($first.is_unique) { 'UNIQUE ' } else { '' }
                $keyNames = ($keys | ForEach-Object {
                    (Identifier $_.ColumnName) + $(if ($_.is_descending_key) { ' DESC NULLS LAST' } else { ' ASC NULLS FIRST' })
                }) -join ', '
                $indexSql = "CREATE ${kind}INDEX $name ON $target ($keyNames)"
                $included = ($index.Group | Where-Object is_included_column | ForEach-Object { Identifier $_.ColumnName }) -join ', '
                if ($included) { $indexSql += " INCLUDE ($included)" }
                if ($first.is_unique) { $indexSql += ' NULLS NOT DISTINCT' }
                if ($first.filter_definition -isnot [DBNull]) { $indexSql += ' WHERE ' + (PgExpression $first.filter_definition $columns) }
                $constraints.Add($indexSql + ';')
            }
        }
        foreach ($check in Read-Source "SELECT name, definition FROM sys.check_constraints WHERE parent_object_id = $($table.object_id)") {
            $constraints.Add("ALTER TABLE $target ADD CONSTRAINT $(Identifier $check.name) CHECK $(PgExpression $check.definition $columns);")
        }
    }

    $foreignKeys = @(Read-Source @'
SELECT f.object_id, f.name AS KeyName, p.name AS FromTable, r.name AS ToTable,
       pc.name AS FromColumn, rc.name AS ToColumn, f.delete_referential_action_desc AS DeleteAction,
       f.update_referential_action_desc AS UpdateAction
FROM sys.foreign_keys f JOIN sys.foreign_key_columns x ON x.constraint_object_id = f.object_id
JOIN sys.tables p ON p.object_id = f.parent_object_id JOIN sys.tables r ON r.object_id = f.referenced_object_id
JOIN sys.columns pc ON pc.object_id = x.parent_object_id AND pc.column_id = x.parent_column_id
JOIN sys.columns rc ON rc.object_id = x.referenced_object_id AND rc.column_id = x.referenced_column_id
ORDER BY f.object_id, x.constraint_column_id
'@)
    foreach ($key in $foreignKeys | Group-Object object_id) {
        $first = $key.Group[0]
        $from = ($key.Group | ForEach-Object { Identifier $_.FromColumn }) -join ', '
        $to = ($key.Group | ForEach-Object { Identifier $_.ToColumn }) -join ', '
        $constraints.Add("ALTER TABLE $(TargetTable $first.FromTable) ADD CONSTRAINT $(Identifier $first.KeyName) " +
            "FOREIGN KEY ($from) REFERENCES $(TargetTable $first.ToTable) ($to) " +
            'ON DELETE ' + $first.DeleteAction.Replace('_', ' ') + ' ON UPDATE ' + $first.UpdateAction.Replace('_', ' ') + ';')
    }
    $rowversion = Read-Source 'SELECT CONVERT(bigint, @@DBTS) AS LastValue'
    $constraints.Add("SELECT setval('dbo.rowversion_sequence', $($rowversion.LastValue), true);")
    $constraints.Add('CREATE TRIGGER set_rowversion BEFORE INSERT OR UPDATE ON dbo."tblChildProfile" FOR EACH ROW EXECUTE FUNCTION dbo.set_child_rowversion();')
    $snapshot.Commit()
} finally {
    $snapshot.Dispose()
    $source.Dispose()
}

$start = [Diagnostics.ProcessStartInfo]::new()
$start.FileName = $Psql
foreach ($part in @($TargetServer, $TargetDatabase, $TargetUser)) {
    if ($part -notmatch '^[a-zA-Z0-9_.:-]+$') { throw 'Invalid PostgreSQL connection argument.' }
}
$start.Arguments = "-q -X -w -v ON_ERROR_STOP=1 -h $TargetServer -p $TargetPort -U $TargetUser -d $TargetDatabase"
$start.UseShellExecute = $false
$start.RedirectStandardInput = $true
$start.EnvironmentVariables['PGCLIENTENCODING'] = 'UTF8'
$process = [Diagnostics.Process]::Start($start)
try {
    $writer = [IO.StreamWriter]::new($process.StandardInput.BaseStream, $utf8)
    try {
        $writer.WriteLine('\set VERBOSITY terse')
        $writer.WriteLine('BEGIN; SET LOCAL TIME ZONE ''UTC''; SET LOCAL standard_conforming_strings TO on;')
        if (-not $TimestampPrecisionOnly) {
            $writer.WriteLine("ALTER DATABASE $(Identifier $TargetDatabase) SET timezone TO 'UTC';")
            foreach ($statement in @($ddl.ToArray()) + @($data.ToArray()) + @($constraints.ToArray()) + @($verification.ToArray())) {
                $writer.WriteLine($statement)
            }
            $writer.WriteLine([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Routines.sql'), $utf8))
        }
        $writer.WriteLine(@'
CREATE SCHEMA migration;
CREATE TABLE migration.source_timestamp_precision (
    source_table text NOT NULL,
    source_row_id bigint NOT NULL,
    source_column text NOT NULL,
    original_utc_value text NOT NULL,
    PRIMARY KEY (source_table, source_row_id, source_column)
);
COMMENT ON TABLE migration.source_timestamp_precision IS
    'Original SQL Server datetime2 values with a seventh fractional digit. This archive records the import snapshot.';
'@)
        if ($timestampValues.Count) {
            $writer.WriteLine('INSERT INTO migration.source_timestamp_precision VALUES ' + ($timestampValues -join ",`n") + ';')
            foreach ($statement in $timestampChecks) { $writer.WriteLine($statement) }
        }
        $writer.WriteLine('COMMIT;')
    } finally {
        $writer.Dispose()
    }
    $process.WaitForExit()
    if ($process.ExitCode -ne 0) { throw "PostgreSQL rejected the import (psql exit $($process.ExitCode))." }
} finally {
    $process.Dispose()
}

[pscustomobject]@{
    Tables = $tables.Count
    RowsVerified = $(if (-not $TimestampPrecisionOnly) { $rowCount })
    ForeignKeys = @($foreignKeys | Group-Object object_id).Count
    ArchivedSubMicrosecondTimestamps = $timestampValues.Count
}
