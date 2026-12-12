"""Vulture whitelist for legitimate public API symbols not called inside src/.

All genuine dead code (_private_key, helper_function, ping_server, unreachable
returns, unused imports) was removed directly from src/. Only public library
contracts and predefined response constants are listed here.
"""

from ru.hse.IAuthorizationSource import IAuthorizationSource
from ru.hse.OperationResponse import OperationResponse
from ru.hse.client.ApiClient import ApiClient
from ru.hse.client.Client import Client

# Public interface contract method and its implementation
IAuthorizationSource.ping
ApiClient.ping

# Public test-introspection hook on Client (documented for white-box tests)
Client.get_account_manager

# Predefined singleton OperationResponse constants (public library API)
OperationResponse.ACCOUNT_MANAGER_RESPONSE
OperationResponse.NO_USER_INCORRECT_PASSWORD_RESPONSE
OperationResponse.UNDEFINED_ERROR_RESPONSE
OperationResponse.SUCCEED_RESPONSE
OperationResponse.NO_MONEY_RESPONSE
OperationResponse.ENCODING_ERROR_RESPONSE
OperationResponse.ALREADY_INITIATED_RESPONSE
OperationResponse.NULL_ARGUMENT_EXCEPTION
