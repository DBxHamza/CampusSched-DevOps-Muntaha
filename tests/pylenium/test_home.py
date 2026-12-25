import os

import pytest
from pylenium.config import PyleniumConfig
from pylenium.driver import Pylenium

from conftest import BASE


@pytest.fixture
def py_browser():
    config = PyleniumConfig()
    config.driver.remote_url = os.environ.get("SELENIUM_URL", "http://localhost:4444")
    config.driver.options = ["headless=new"]
    browser = Pylenium(config)
    yield browser
    browser.quit()


def test_login_fields(py_browser):
    py_browser.visit(f"{BASE}/login")
    assert py_browser.get("#email").should().be_visible()
    assert py_browser.get("#password").should().be_visible()
