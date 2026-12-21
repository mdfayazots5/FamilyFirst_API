# syntax=docker/dockerfile:1
# Builds the FamilyFirst API. All configuration comes from environment variables: appsettings files are not in Git.

FROM mcr.microsoft.com/dotnet/sdk:8.0 AS build
WORKDIR /src

# Restore first, so the package layer is reused until a project file changes.
COPY FamilyFirst.Domain/FamilyFirst.Domain.csproj FamilyFirst.Domain/
COPY FamilyFirst.Application/FamilyFirst.Application.csproj FamilyFirst.Application/
COPY FamilyFirst.Infrastructure/FamilyFirst.Infrastructure.csproj FamilyFirst.Infrastructure/
COPY FamilyFirst.API/FamilyFirst.API.csproj FamilyFirst.API/
RUN dotnet restore FamilyFirst.API/FamilyFirst.API.csproj

COPY . .
RUN dotnet publish FamilyFirst.API/FamilyFirst.API.csproj -c Release -o /app --no-restore

FROM mcr.microsoft.com/dotnet/aspnet:8.0
WORKDIR /app
COPY --from=build /app .

# Supabase signs its database certificates with its own CA. Npgsql reads this path for SSL Mode=VerifyFull.
COPY certs/supabase-root-2021.crt /app/certs/
ENV PGSSLROOTCERT=/app/certs/supabase-root-2021.crt

# Render routes traffic to port 10000 by default.
ENV ASPNETCORE_HTTP_PORTS=10000
EXPOSE 10000

# Non-root user provided by the .NET image.
USER $APP_UID
ENTRYPOINT ["dotnet", "FamilyFirst.API.dll"]
