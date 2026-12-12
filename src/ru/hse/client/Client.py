from typing import FrozenSet, Optional, Union

from ru.hse.Account import Account
from ru.hse.IAccountDataSource import IAccountDataSource
from ru.hse.IAuthorizationSource import IAuthorizationSource
from ru.hse.OperationException import OperationException
from ru.hse.OperationResponse import OperationResponse
from ru.hse.client.AccountManager import AccountManager
from ru.hse.client.ApiClient import ApiClient


class Client:
    _REGISTER_RETHROW: FrozenSet[int] = frozenset(
        {
            OperationResponse.NULL_ARGUMENT,
            OperationResponse.ALREADY_INITIATED,
            OperationResponse.UNDEFINED_ERROR,
            OperationResponse.CONNECTION_ERROR,
        }
    )
    _LOGIN_RETHROW: FrozenSet[int] = frozenset(
        {
            OperationResponse.NULL_ARGUMENT,
            OperationResponse.UNDEFINED_ERROR,
            OperationResponse.CONNECTION_ERROR,
            OperationResponse.ALREADY_LOGGED,
            OperationResponse.NO_USER_INCORRECT_PASSWORD,
        }
    )
    _LOGOUT_RETHROW: FrozenSet[int] = frozenset(
        {
            OperationResponse.UNDEFINED_ERROR,
            OperationResponse.NULL_ARGUMENT,
            OperationResponse.NOT_LOGGED,
            OperationResponse.INCORRECT_SESSION,
            OperationResponse.CONNECTION_ERROR,
        }
    )

    def __init__(
        self,
        auth_source: Union[str, IAuthorizationSource],
        data_source: Optional[IAccountDataSource],
    ) -> None:
        if isinstance(auth_source, str) and data_source is None:
            base_api_client = ApiClient(auth_source)
            self.account_manager = AccountManager(base_api_client, base_api_client)
        elif not isinstance(auth_source, str) and data_source is not None:
            self.account_manager = AccountManager(auth_source, data_source)
        else:
            raise OperationException(
                OperationResponse(code=OperationResponse.NULL_ARGUMENT)
            )

    # Для тестов только, не использовать в производственном коде
    def get_account_manager(self) -> AccountManager:
        return self.account_manager

    def _process_new_exceptions(
        self, start_size: int, rethrow_codes: FrozenSet[int]
    ) -> None:
        for oe in self.account_manager.get_exceptions()[start_size:]:
            if oe.response.code in rethrow_codes:
                raise oe
            print(oe)

    @staticmethod
    def _unwrap_balance_response(response: OperationResponse) -> float:
        if response.code == OperationResponse.SUCCEED:
            return response.body
        if response.code == OperationResponse.INCORRECT_RESPONSE:
            print(response)
            return float("nan")
        raise OperationException(response)

    def register(self, login: str, password: str) -> Optional[Account]:
        size = len(self.account_manager.get_exceptions())
        account = self.account_manager.register(login, password)
        if account is None:
            self._process_new_exceptions(size, self._REGISTER_RETHROW)
        return account

    def login(self, login: str, password: str) -> Optional[Account]:
        size = len(self.account_manager.get_exceptions())
        account = self.account_manager.login(login, password)
        if account is None:
            self._process_new_exceptions(size, self._LOGIN_RETHROW)
        return account

    def logout(self, account: Account) -> bool:
        size = len(self.account_manager.get_exceptions())
        result = self.account_manager.logout(account)
        if not result:
            self._process_new_exceptions(size, self._LOGOUT_RETHROW)
        return result

    @staticmethod
    def get_balance(account: Account) -> float:
        return Client._unwrap_balance_response(account.get_balance())

    @staticmethod
    def withdraw(account: Account, amount: float) -> float:
        return Client._unwrap_balance_response(account.withdraw(amount))

    @staticmethod
    def deposit(account: Account, amount: float) -> float:
        return Client._unwrap_balance_response(account.deposit(amount))
