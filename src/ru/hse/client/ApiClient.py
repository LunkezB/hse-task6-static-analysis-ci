import socket
from typing import Any, Dict

import requests

from ru.hse.IAccountDataSource import IAccountDataSource
from ru.hse.IAuthorizationSource import IAuthorizationSource
from ru.hse.OperationResponse import OperationResponse


class ApiClient(IAccountDataSource, IAuthorizationSource):
    DEFAULT_TIMEOUT = 10

    def __init__(self, url: str) -> None:
        self.connection_uri = url

    def _post(self, endpoint: str, payload: Dict[str, Any]) -> OperationResponse:
        headers = {"Content-Type": "application/json"}
        try:
            response = requests.post(
                f"{self.connection_uri}{endpoint}",
                json=payload,
                headers=headers,
                timeout=self.DEFAULT_TIMEOUT,
            )
            response.raise_for_status()
            return OperationResponse.from_string(response.text)
        except requests.ConnectionError as ce:
            return OperationResponse(OperationResponse.CONNECTION_ERROR, str(ce))
        except Exception as e:
            return OperationResponse(OperationResponse.UNDEFINED_ERROR, str(e))

    def withdraw(self, login: str, session: int, balance: float) -> OperationResponse:
        payload = {"login": login, "session": session, "amount": balance}
        return self._post("/account/withdraw", payload)

    def deposit(self, login: str, session: int, balance: float) -> OperationResponse:
        payload = {"login": login, "session": session, "amount": balance}
        return self._post("/account/deposit", payload)

    def get_balance(self, login: str, session: int) -> OperationResponse:
        payload = {"login": login, "session": session}
        return self._post("/account/balance", payload)

    def register(self, login: str, password: str) -> OperationResponse:
        payload = {"login": login, "password": password}
        return self._post("/register", payload)

    def ping(self, host: str, retry_count: int) -> bool:
        attempts = max(1, retry_count)
        for _ in range(attempts):
            try:
                socket.getaddrinfo(host, None)
                return True
            except OSError:
                continue
        return False

    def login(self, login: str, password: str) -> OperationResponse:
        payload = {"login": login, "password": password}
        return self._post("/login", payload)

    def logout(self, login: str, active_session: int) -> OperationResponse:
        payload = {"login": login, "session": active_session}
        return self._post("/account/logout", payload)
