Implement **Phase 1 of the Sandypaws CRM application** using the existing project architecture, database schema, and frontend prototype as the primary references.

The Phase 1 scope includes:

1. User authentication and login.
2. Dashboard.
3. Pre-booking module.

Before implementation, thoroughly analyse the provided project files and understand the existing architecture, database structure, and prototype.

## 1. Project Structure and Reference Directories

The project contains the following reference directories:

- **Project Architecture:** `/references/Project-Architecture`
  - Contains the proposed application architecture and technical guidelines.
  - Follow this architecture when implementing the application.

- **Database:** `/database`
  - Contains the SQL files defining the database schema, tables, relationships, stored procedures, views, and other database objects.
  - Use these files as the authoritative reference for database implementation.

- **Frontend Prototype:** `/frontend-prototype`
  - Contains the existing clickable frontend prototype.
  - Use it as the reference for UI design, layout, navigation, form structure, field order, labels, input elements, and user interactions.

Create and maintain the following implementation directories:

- `/backend` – All backend application code, APIs, business logic, authentication, database connectivity, and related services.
- `/frontend` – All frontend application code, pages, components, styles, routing, and API integrations.
- `/docs` – Technical documentation, implementation notes, setup instructions, API documentation, and other relevant project documentation.

Do not place backend or frontend implementation files inside the reference directories.

## 2. Database Configuration

The local development environment uses Microsoft SQL Server.

- SQL Server is already installed and running locally.
- Installation directory: `C:/Program Files/Microsoft SQL Server`
- Database name: `SandyPawsCRM`
- All SQL files from the `/database` directory have already been successfully imported.

Connect the backend application to the existing `SandyPawsCRM` database.

Important requirements:

- Analyse the existing database schema before writing backend code.
- Reuse the existing tables, relationships, views, and stored procedures wherever applicable.
- Do not unnecessarily recreate or duplicate existing database objects.
- Do not modify the existing schema without identifying a genuine requirement.
- If schema changes are necessary, document the reason and provide separate, version-controlled migration scripts.
- Use environment variables for database credentials and connection settings. Never hardcode credentials in source code.
- Do not drop, truncate, or reset existing database tables or data.

## 3. Phase 1 – Functional Scope

### A. User Authentication and Login

Implement the complete authentication workflow based on the project architecture and database design.

Include the following, wherever applicable to the existing requirements:

- User login with appropriate credentials.
- Secure password verification and password storage.
- Authentication token/session management.
- Role-based access control and permission validation.
- Protected frontend routes and backend APIs.
- Logout and session/token invalidation.
- Appropriate validation and error handling.
- Handling of inactive, disabled, or unauthorised users according to the database structure.

Ensure authentication is implemented securely on both frontend and backend. Do not rely only on frontend route protection for access control.

### B. Dashboard

Implement the dashboard using the existing frontend prototype and project requirements.

- Follow the prototype's dashboard layout, visual hierarchy, navigation, cards, tables, and other UI components.
- Use actual database-backed information wherever the required data is available.
- Implement dashboard API endpoints for the required information.
- Apply authentication and role-based access restrictions.
- Avoid introducing fabricated business data or unrelated dashboard metrics.

### C. Pre-Booking Module

Implement the complete Phase 1 pre-booking workflow based on the frontend prototype and database schema.

Requirements:

- Reproduce the prototype's screens, form structure, field order, labels, input types, dropdowns, and user interactions.
- Use only the fields and data supported by the prototype, project requirements, and database design.
- Implement the required frontend validations.
- Implement corresponding backend validation and business logic.
- Connect all relevant forms and interactions to the backend APIs.
- Persist data in the existing database structure.
- Implement appropriate loading, success, validation, and error states.
- Ensure the pre-booking workflow is functional end to end.

The prototype is the primary UI reference. Do not redesign the screens or introduce unnecessary changes to the established design.

## 4. Application Architecture and Production Deployment

The production application will use **a single domain name**, for example:

`https://sandypawscrm.com`

There will not be separate public domains for the frontend and backend.

Design the application deployment architecture accordingly:

- Serve the frontend through the main domain.
- Expose backend APIs through an appropriate path under the same domain, such as `/api`.
- Configure frontend API calls to use the same-origin API path.
- Configure routing and reverse proxy behaviour appropriately.
- Ensure authentication cookies/tokens and CORS/security settings are compatible with this single-domain architecture.
- Keep the implementation suitable for deployment to a production environment.

Do not assume that the local SQL Server installation path or local database connection settings will be identical in production. Keep environment-specific configurations separate.

## 5. Development Standards

- Follow the architecture defined in `/references/Project-Architecture`.
- Use the technology stack specified in the architecture document. Do not independently replace the proposed technologies without a justified reason.
- Maintain a clean separation between frontend, backend, database access, business logic, and API layers.
- Implement reusable components and services.
- Use consistent naming conventions and project structure.
- Implement proper API validation, exception handling, and meaningful error responses.
- Apply secure coding practices, especially for authentication and user data.
- Avoid duplicated code and unnecessary dependencies.
- Keep the code maintainable and scalable for future phases.

## 6. Implementation and Testing Approach

Follow a systematic development process:

**Step 1 – Analyse**
- Review all files in `/references/Project-Architecture`.
- Analyse the SQL files in `/database`.
- Inspect the complete `/frontend-prototype`.
- Understand the database entities, relationships, and expected pre-booking workflow.
- Identify dependencies and any gaps or conflicts between the architecture, database, and prototype.

**Step 2 – Prepare**
- Establish the `/backend`, `/frontend`, and `/docs` structures.
- Configure the required development environment.
- Establish the SQL Server database connection.
- Define API contracts and frontend/backend integration.

**Step 3 – Implement**
- Develop authentication and access control.
- Develop the dashboard.
- Develop the pre-booking module.
- Integrate frontend screens with backend APIs and the existing database.

**Step 4 – Test**
- Test authentication, login, logout, and protected routes.
- Test role-based access restrictions.
- Test dashboard data and API responses.
- Test the complete pre-booking workflow, including form validations and database persistence.
- Test error handling and invalid inputs.
- Verify frontend/backend integration.
- Resolve any issues identified during testing.

Do not run destructive database tests against the existing `SandyPawsCRM` database. Use safe test data and ensure that existing records are preserved.

## 7. Documentation

Maintain the `/docs` directory with the following documentation:

- Implemented application architecture.
- Local development and setup instructions.
- Database connection and configuration instructions.
- Authentication implementation and security approach.
- API endpoint documentation.
- Dashboard and pre-booking implementation details.
- Testing approach and implementation status.
- Any database changes or migration instructions.

Keep documentation updated as development progresses.

## 8. Scope Control and Future Phase Readiness

This task is strictly limited to **Phase 1: Authentication, Login, Dashboard, and Pre-Booking**.

- Do not implement post-booking or other future-phase modules.
- Do not introduce features that are outside Phase 1.
- Structure the code so that future modules can be added without major architectural changes.
- Do not break or overwrite the supplied reference files or existing database data.
- Do not treat prototype-only interactions as completed backend functionality; implement the required integrations.

## Expected Deliverable

A working Phase 1 Sandypaws CRM application with:

1. Functional and secure user authentication.
2. Login and protected application navigation.
3. Database-integrated dashboard.
4. Fully functional pre-booking workflow.
5. Separate `/backend` and `/frontend` implementations.
6. Proper integration with the existing `SandyPawsCRM` SQL Server database.
7. Production-ready single-domain routing architecture.
8. Technical documentation under `/docs`.

**Important:** First understand the architecture, database, and prototype. Then implement the application systematically, testing each module before proceeding to the next. Do not merely reproduce the prototype visually; deliver a functioning application with real backend and database integration.