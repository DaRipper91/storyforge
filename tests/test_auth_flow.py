"""
Offline checks for the desktop Google OAuth path in storyforge.auth.

They build the same InstalledAppFlow that authenticate_google_user() uses and
drive the client side of the OAuth chain (google-auth-oauthlib ->
requests-oauthlib -> oauthlib) without opening a browser or touching the
network, so a dependency bump that breaks that chain fails in CI.
"""
from urllib.parse import parse_qs, urlparse

import pytest
from google_auth_oauthlib.flow import InstalledAppFlow

from storyforge import auth

_CLIENT_CONFIG = {
    "installed": {
        "client_id": "test-client-id.apps.googleusercontent.com",
        "client_secret": "test-client-secret",
        "auth_uri": "https://accounts.google.com/o/oauth2/auth",
        "token_uri": "https://oauth2.googleapis.com/token",
        "redirect_uris": ["http://localhost"],
    }
}


def _flow() -> InstalledAppFlow:
    flow = InstalledAppFlow.from_client_config(_CLIENT_CONFIG, auth.DEFAULT_SCOPES)
    flow.redirect_uri = "http://localhost:8080/"
    return flow


def test_authorization_url_carries_client_scopes_and_pkce():
    url, state = _flow().authorization_url(prompt="consent")
    parsed = urlparse(url)
    query = parse_qs(parsed.query)

    assert parsed.netloc == "accounts.google.com"
    assert query["client_id"] == [_CLIENT_CONFIG["installed"]["client_id"]]
    assert query["response_type"] == ["code"]
    assert query["redirect_uri"] == ["http://localhost:8080/"]
    assert set(query["scope"][0].split()) == set(auth.DEFAULT_SCOPES)
    assert query["state"] == [state]
    assert query["code_challenge_method"] == ["S256"]
    assert query["code_challenge"][0]


def test_token_response_is_parsed_by_oauth_client():
    flow = _flow()
    flow.authorization_url()
    client = flow.oauth2session._client

    token = client.parse_request_body_response(
        '{"access_token": "abc", "token_type": "Bearer", "expires_in": "3599",'
        ' "refresh_token": "def", "scope": "openid"}',
        scope=["openid"],
    )

    assert token["access_token"] == "abc"
    assert token["refresh_token"] == "def"
    assert isinstance(token["expires_at"], int)


def test_missing_client_credentials_raise_before_any_flow(tmp_path, monkeypatch):
    from storyforge.config import settings

    monkeypatch.setattr(settings, "google_client_id", "")
    monkeypatch.setattr(settings, "google_client_secret", "")

    with pytest.raises(RuntimeError, match="STORYFORGE_GOOGLE_CLIENT_ID"):
        auth.authenticate_google_user(token_path=str(tmp_path / "token.json"))
