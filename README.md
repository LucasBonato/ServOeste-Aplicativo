<div style="display: flex; justify-content: center; align-items: center; flex-direction: column;">
    <br>
    <img src="https://servoeste.com.br/image/serveoeste.png" alt="Serv-Oeste">
    <hr/>
    <p>
      <img loading="lazy" src="http://img.shields.io/static/v1?label=STATUS&message=EM%20DESENVOLVIMENTO&color=GREEN&style=for-the-badge" alt="Status"/>
    </p>
    <p style="text-align: center">
        Front-end Flutter do sistema Serv-Oeste. A aplicação consome uma API HTTP configurada em <code>lib/core/http/server_endpoints.dart</code>.
    </p>
</div>

<hr/>

## Summary

- [Project overview](#project-overview)
- [Tech stack](#tech-stack)
- [Architecture](#architecture)
- [Folder structure](#folder-structure)
- [State management](#state-management)
- [Networking](#networking)
- [Authentication flow](#authentication-flow)
- [Navigation and routing](#navigation-and-routing)
- [How to run](#how-to-run)

---

## Project overview

This repository contains the Flutter client for a service-management workflow. The implemented responsibilities include:

- **Authentication**: login/logout, persistent token storage, and automatic session recovery by refreshing tokens.
- **Services (`servico`)**: list with filters + pagination, create/update, and a home dashboard that loads a weekly agenda.
- **Clients (`cliente`)** and **Technicians (`tecnico`)**: list/search, create/update, and list delete/disable flows.
- **Users (`user`)**: list, create/update, and delete users (the UI filters out `ADMIN` users from the list view).
- **PDF generation**: budget (`orcamento`), receipt (`recibo`), and visits report (`relatorioVisitas`) generated from service detail context.

### Service lifecycle (UI/status domain)

The status values used by the UI are defined in `lib/core/constants/constants.dart` (`Constants.situationServiceList`). The following diagram documents the supported lifecycle transitions as represented in the project documentation style:

```mermaid
flowchart TD
    1[Aguardando agendamento] --> 2[Aguardando atendimento]
    2 -->|Problema identificado| 3[Aguardando orçamento]
    2 -->|Sem defeito| 3.1["Sem defeito (fim)"]
    2 -->|Cancelado| 3.2["Cancelado (fim)"]

    3 -->|Aguardando aprovação| 4[Aguardando aprovação do cliente]

    4 -->|Aprovado| 5[Orçamento aprovado]
    4 -->|Não aprovado| 5.1["Não aprovado pelo cliente (fim)"]
    4 -->|Compra| 5.2["Compra (fim)"]

    5 -->|Aguardando retirada| 6[Aguardando cliente retirar]

    6 -->|Garantia| 7[Garantia]
    6 -->|Não retira há 3 meses| 7.1[Não retira há 3 meses]
    6 -->|Resolvido| 9["Resolvido (fim)"]

    7 -->|Resolvido| 9["Resolvido (fim)"]
    7.1 -->|Resolvido| 9["Resolvido (fim)"]

    8 -->|Resolvido| 9["Resolvido (fim)"]
```

## Tech stack

### Runtime

| Category                  | Choice                                      | Evidence in repo                                                       |
| ------------------------- | ------------------------------------------- | ---------------------------------------------------------------------- |
| Language                  | Dart (`>=3.3.0 <4.0.0`)                     | `pubspec.yaml`                                                         |
| Flutter channel           | `stable`                                    | `.metadata`                                                            |
| State management          | `bloc` + `flutter_bloc`                     | `lib/features/**/presentation/bloc/*_bloc.dart`                        |
| DI / service access       | `provider`                                  | `lib/main.dart`, `lib/core/di/app_dependencies.dart`                   |
| HTTP client               | `dio`                                       | `lib/core/http/dio_service.dart` and feature `*_client.dart`           |
| Functional error handling | `Either<L, R>` via `dartz`                  | repositories/clients return `Either<ErrorEntity, T>`                   |
| Secure storage            | `flutter_secure_storage`                    | `lib/core/services/flutter_secure_storage_service.dart`                |
| Cookies                   | `dio_cookie_manager` + `cookie_jar`         | `lib/core/http/dio_service.dart`                                       |
| PDF                       | `pdf` + `printing`                          | `lib/shared/pdfs/*`                                                    |
| Validation                | `lucid_validation` (and feature validators) | e.g. `features/servico/domain/validators/servico_validator.dart` usage |
| Logging                   | `dartastic_opentelemetry` (OTLP/HTTP)       | `lib/core/observability/` (AppLogger, OTel SDK)                        |

### App entrypoint and wiring

The app is wired in `lib/main.dart` using `MultiBlocProvider` (feature blocs) and `MultiProvider` (shared services like `NavigationService` and `SecureStorageService`).

## Architecture

### Architectural boundaries

The codebase follows a feature-first modular structure with an explicit separation between:

- **Presentation**: Screens/widgets + BLoCs (UI-driven state and orchestration)
- **Domain**: entities, form models, validators, repository interfaces
- **Data**: Dio clients and repository implementations that call the backend

Cross-cutting infrastructure (HTTP, routing, navigation, DI, secure storage) lives under `lib/core/`. Reusable UI and helpers live under `lib/shared/`.

### Dependency graph (high level)

```mermaid
flowchart LR
  UI[Presentation: Screens/Widgets] --> BLoC[Presentation: BLoC]
  BLoC --> Repo[Domain: Repository interface]
  Repo --> RepoImpl[Data: Repository implementation]
  RepoImpl --> Client[Data: Dio client]
  Client --> Dio[DioService]

  Dio --> Interceptors[Interceptors]
  Interceptors --> Storage[SecureStorageService]
  Interceptors --> AuthRepo[AuthRepository]

  UI --> Router[CustomRouter + Routes + Args]
  UI --> NavService[NavigationService]
  NavService --> NavigatorKey[GlobalKey&lt;NavigatorState&gt;]
```

## Folder structure

```text
serv_oeste/
├── lib/
│   ├── main.dart
│   ├── core/
│   │   ├── constants/                 # UI constants and enumerations (e.g., service/technician status lists)
│   │   ├── di/                        # Manual dependency wiring (AppDependencies)
│   │   ├── errors/                    # Error normalization (DioException -> ErrorEntity)
│   │   ├── http/                      # DioService + interceptors + endpoint constants
│   │   ├── navigation/                # NavigationService + AppNavigationService
│   │   ├── routing/                   # Routes, CustomRouter, typed route args
│   │   ├── security/                  # JWT decode helpers used by UI/layout logic
│   │   └── services/                  # Secure storage abstraction + implementation
│   ├── features/
│   │   ├── auth/                      # login/logout + token persistence
│   │   ├── home/                      # weekly agenda dashboard (services)
│   │   ├── servico/                   # services: list/filter/create/update + PDF actions on detail
│   │   ├── cliente/                   # clients: list/search/create/update/delete list
│   │   ├── tecnico/                   # technicians: list/search/create/update/disable list
│   │   ├── user/                      # users: list/create/update/delete
│   │   └── endereco/                  # address feature (data/domain/presentation present)
│   └── shared/
│       ├── bloc/                      # BaseEntityBloc + ListaBloc (multi-select state for lists)
│       ├── models/                    # ErrorEntity, PageContent, enums
│       ├── pdfs/                      # PDF builders using pdf/printing
│       ├── utils/                     # formatters, debouncer, extensions
│       └── widgets/                   # base screens, form fields, layout components
└── pubspec.yaml
```

## State management

### BLoC conventions

Feature blocs live under `lib/features/<feature>/presentation/bloc/` and typically:

- extend `BaseEntityBloc<Event, State>` (`lib/shared/bloc/base_entity_bloc.dart`)
- declare `part '<feature>_event.dart'` and `part '<feature>_state.dart'`
- expose list/search and CRUD events, emitting typed states consumed by screens via `BlocBuilder`, `BlocConsumer`, and `BlocListener`.

#### `BaseEntityBloc.handleRequest` contract

`BaseEntityBloc` centralizes a common “emit loading → call repository → emit error or run success callback” pattern. Conceptually:

```dart
Future<void> handleRequest<T>({
  required Emitter<State> emit,
  required Future<Either<ErrorEntity, T>> Function() request,
  required FutureOr<void> Function(T result) onSuccess,
  void Function(ErrorEntity error)? onError,
  State? loading,
});
```

This is the core mechanism used by `AuthBloc`, `ClienteBloc`, `TecnicoBloc`, `ServicoBloc`, `EnderecoBloc`, and `UserBloc`.

### List screens: selection and pagination

List screens implement a shared UX pattern via:

- `BaseListScreen<T>` / `BaseListScreenState<T>` (`lib/shared/widgets/screen/base_list_screen.dart`)
  - shared navigation helpers (`onNavigateToCreateScreen`, `onNavigateToUpdateScreen`)
  - debounced search (`Debouncer`)
  - shared grid/list rendering + pagination wiring
- `ListaBloc` (`lib/shared/bloc/list/lista_bloc.dart`)
  - maintains `selectedIds` for multi-select mode
  - used by screens like `ClienteScreen`, `TecnicoScreen`, `ServicoScreen` to switch FAB actions based on selection state.

### Forms and validation

There are two form patterns:

1. **Feature-specific forms** using domain form objects and validators (e.g., `ServicoUpdateScreen` uses `ServicoForm`, `ClienteForm`, and `ServicoValidator`).
2. **Reusable form renderer**: `BaseEntityForm` (`lib/shared/widgets/screen/base_entity_form.dart`) which:
   - builds responsive rows from `SearchInputField` descriptors (`TextFormInputField`, `DropdownInputField`, `DatePickerInputField`, etc.)
   - disables inputs while the provided `isLoading(state)` predicate is true
   - shows SnackBars and pops the route (`Navigator.pop(context, true)`) on success.

## Networking

### Endpoints

The backend base URL and endpoint paths are defined in `lib/core/http/server_endpoints.dart`.

| Item             | Value                                                                       |
| ---------------- | --------------------------------------------------------------------------- |
| Base URL         | `http://localhost:8080/api/`                                                |
| Auth endpoints   | `auth/login`, `auth/refresh`, `auth/logout`                                 |
| Domain endpoints | `user`, `tecnico`, `cliente`, `servico`, `endereco` (plus `find` endpoints) |

### Dio configuration

`DioService` (`lib/core/http/dio_service.dart`) builds a single Dio instance with:

- `BaseOptions(baseUrl, json contentType/responseType, 10s timeouts)`
- cookie persistence via `CookieManager(CookieJar())`
- optional dev logging (`DioInterceptor`) when `Constants.isDev == true`
- authentication interceptors added once via `addAuthInterceptors(...)`.

### Interceptors

| Interceptor                 | Added by                                        | Purpose                                                                                   |
| --------------------------- | ----------------------------------------------- | ----------------------------------------------------------------------------------------- |
| `OtelInterceptor`           | `DioService` constructor                        | OTel client span per request, `traceparent`/`baggage` injection, HTTP metrics             |
| `DioInterceptor` (dev only) | `DioService` constructor when `Constants.isDev` | request/response logging and cookie header cleanup                                        |
| `AuthInterceptor`           | `DioService.addAuthInterceptors`                | injects `Authorization: Bearer <accessToken>` if available                                |
| `TokenRefreshInterceptor`   | `DioService.addAuthInterceptors`                | refreshes tokens on `401/403`, retries failed requests, and redirects to login on failure |

### Error normalization

All Dio clients map `DioException` into a shared `ErrorEntity` via `ErrorHandler.onRequestError(...)` (`lib/core/errors/error_handler.dart`).

## Authentication flow

### Login, token persistence, and navigation to Home

```mermaid
sequenceDiagram
  autonumber
  participant UI as LoginScreen
  participant B as AuthBloc
  participant R as AuthRepository
  participant C as AuthClient
  participant D as Dio
  participant S as SecureStorageService
  participant N as NavigationService

  UI->>B: AuthLoginEvent(username, password)
  B->>R: login(username, password)
  R->>C: login(...)
  C->>D: POST auth/login
  D-->>C: 200 {accessToken, refreshToken}
  C-->>R: Right(AuthResponse)
  R-->>B: Right(AuthResponse)
  B->>S: saveTokens(accessToken, refreshToken)
  B-->>UI: AuthLoginSuccessState
  UI->>N: goToHome() (pushNamedAndRemoveUntil)
```

### Automatic token refresh on expired session

`TokenRefreshInterceptor` intercepts `401` and `403` responses (except refresh endpoint), performs a single refresh in-flight, queues concurrent failing requests, then retries them with the updated access token. On refresh failure it deletes stored tokens and triggers `NavigationService.goToLogin()`.

```mermaid
sequenceDiagram
  autonumber
  participant UI as Feature screen
  participant D as Dio
  participant A as AuthInterceptor
  participant T as TokenRefreshInterceptor
  participant S as SecureStorageService
  participant R as AuthRepository
  participant N as NavigationService

  UI->>D: request (protected endpoint)
  D->>A: onRequest
  A->>S: getAccessToken()
  A-->>D: set Authorization header
  D-->>UI: 401/403 error

  D->>T: onError(401/403)
  T->>R: refreshToken()
  R-->>T: Either(ErrorEntity, AuthResponse)

  alt refresh success
    T->>S: saveTokens(new access, new refresh)
    T->>D: retry original request with new Authorization
    D-->>UI: original response resolved
  else refresh failed
    T->>S: deleteTokens()
    T->>N: onTokenRefreshFailed -> goToLogin()
    T-->>UI: propagate original error
  end
```

## Navigation and routing

### Router model

The app uses named routes with a single router entrypoint:

- `MaterialApp.onGenerateRoute` -> `CustomRouter.onGenerateRoute` (`lib/core/routing/custom_router.dart`)
- Route names are constants in `lib/core/routing/routes.dart`
- Arguments are passed via typed args classes in `lib/core/routing/args/` and cast inside `CustomRouter`.

### Routes map

| Route constant         | Path             | Screen/widget             | Arguments                                                 |
| ---------------------- | ---------------- | ------------------------- | --------------------------------------------------------- |
| `Routes.home`          | `/home`          | `BaseLayout`              | none                                                      |
| `Routes.login`         | `/login`         | `LoginScreen`             | none                                                      |
| `Routes.tecnico`       | `/tecnico`       | `TecnicoScreen`           | none                                                      |
| `Routes.tecnicoCreate` | `/createTecnico` | `TecnicoCreateScreen`     | none                                                      |
| `Routes.tecnicoUpdate` | `/updateTecnico` | `TecnicoUpdateScreen`     | `TecnicoUpdateArgs { id }`                                |
| `Routes.cliente`       | `/cliente`       | `ClienteScreen`           | none                                                      |
| `Routes.clienteCreate` | `/createCliente` | `ClienteCreateScreen`     | none                                                      |
| `Routes.clienteUpdate` | `/updateCliente` | `ClienteUpdateScreen`     | `ClienteUpdateArgs { id }`                                |
| `Routes.servico`       | `/servico`       | `ServicoScreen`           | none                                                      |
| `Routes.servicoCreate` | `/createServico` | `ServicoCreateScreen`     | `ServicoCreateArgs { isClientAndService }`                |
| `Routes.servicoUpdate` | `/updateServico` | `ServicoUpdateScreen`     | `ServicoUpdateArgs { id, clientId }`                      |
| `Routes.servicoFilter` | `/filterServico` | `ServicoFilterFormWidget` | `ServicoFilterFormArgs { bloc, title, submitText, form }` |
| `Routes.user`          | `/user`          | `UserScreen`              | none                                                      |
| `Routes.userCreate`    | `/createUser`    | `UserCreateScreen`        | none                                                      |
| `Routes.userUpdate`    | `/updateUser`    | `UserUpdateScreen`        | `UserUpdateArgs { id, username, role }`                   |

### Global navigation (`NavigationService`)

The project defines a minimal `NavigationService` abstraction to support navigation outside widget contexts. `AppNavigationService` holds a `GlobalKey<NavigatorState>` and performs stack resets via:

- `goToLogin()` -> `pushNamedAndRemoveUntil(Routes.login, (_) => false)`
- `goToHome()` -> `pushNamedAndRemoveUntil(Routes.home, (_) => false)`

This is used by infrastructure (token refresh failure callback) and by the login screen after successful authentication.

### Shell layout and nested navigators

The home shell (`BaseLayout`) implements a tabbed UX with independent navigation stacks per tab:

- A list of `GlobalKey<NavigatorState>` is created for each tab.
- Each tab is rendered via an `Offstage` `Navigator`, so switching tabs keeps the per-tab stack.

```mermaid
flowchart TD
  App[MaterialApp] --> Router[CustomRouter]
  Router --> BaseLayout[BaseLayout /home]
  BaseLayout --> Nav0[Navigator Tab 0]
  BaseLayout --> Nav1[Navigator Tab 1]
  BaseLayout --> Nav2[Navigator Tab 2]
  BaseLayout --> Nav3[Navigator Tab 3]
  BaseLayout --> Nav4["Navigator Tab 4 (admin only)"]
```

## How to run

### Prerequisites

This client expects a backend API reachable at `ServerEndpoints.baseUrl` (default: `http://localhost:8080/api/`, configurable via the `API_URL` variable in `.env`).

### Install dependencies

```bash
flutter pub get
```

### Run

```bash
flutter run --dart-define-from-file=.env
```

### Configuration

Build-time configuration lives in a .env file at the project root (copy .env.example to .env and adjust the values). The file is read by Flutter's native --dart-define-from-file flag â€” values are compiled into the binary, so it works on all platforms (mobile, desktop) and needs no runtime file handling.

| Key                         | Default                           | Notes                                                                        |
| --------------------------- | --------------------------------- | ---------------------------------------------------------------------------- |
| OTEL_SDK_DISABLED           | false                             | Set true to disable exporting traces, logs, and metrics                     |
| API_URL                     | http://localhost:8080/api/        | Backend base URL (ServerEndpoints.baseUrl)                                   |
| OTEL_EXPORTER_OTLP_ENDPOINT | http://localhost:4318             | OTLP/HTTP endpoint of the traces/logs/metrics collector                      |
| OTEL_LOG_LEVEL              | '' (all)                          | Minimum severity for exported log records ( race/debug/info/warn/error/atal/ |
| one)                        |
| OTEL_TRACES_SAMPLER         | lways_on                          | lways_on/lways_off/ raceidratio/parentbased/parentbased_traceidratio         |
| OTEL_TRACES_SAMPLER_RATIO   | 1.0                               | Sampling ratio for the ratio samplers (0.0-1.0)                              |
| OTEL_LOG_PRINT              | rue                               | Capture print() calls as OTel logs                                           |
| Dev logging toggle          | lib/core/constants/constants.dart | Constants.isDev controls DioInterceptor (not env-driven)                     |

Run:

`ash
flutter run --dart-define-from-file=.env
`

Build (values are compiled into the executable):

`ash
flutter build windows --dart-define-from-file=.env   # desktop
flutter build apk --dart-define-from-file=.env        # android
`

Individual --dart-define=KEY=value flags still win over the file for that key. Telemetry (traces, logs, metrics) is exported via OTLP/HTTP and visible in the Aspire dashboard (http://localhost:18888).

### Trace correlation with the backend

The app propagates trace context to the backend (`servOeste` API) on every HTTP request via `lib/core/http/otel_interceptor.dart`:

- W3C `traceparent`/`tracestate` are injected by `Tracing.injectPropagation` (`lib/core/observability/tracing.dart`), so backend spans join the same trace as the client span.
- `baggage` carries `user.id=<username>` (JWT `sub` claim), which the backend maps to its `enduser.id` span attribute and MDC `userId` log field.
- Every client HTTP span carries `enduser.id`; all manual spans created through `Tracing.trace` (auth, report generation, etc.) also get `enduser.id` automatically.
- The user id is derived from the access token at login, restored at app startup when a token is persisted, and re-derived after token refresh.
- On errors, the backend returns a `traceId` in the ProblemDetail body and a `trace-id` response header; the app surfaces it in error messages (`ErrorEntity.fullDetail`, e.g. "Trace ID: ...") for support correlation.

---
