"""FastAPI application factory and public health endpoint."""

from fastapi import FastAPI


def create_app() -> FastAPI:
    """Create the API application."""

    application = FastAPI(title="DocFinder API", version="0.1.0")

    @application.get("/health", tags=["health"])
    def health() -> dict[str, str]:
        """Report that the API process is responsive."""

        return {"status": "ok"}

    return application


app = create_app()
