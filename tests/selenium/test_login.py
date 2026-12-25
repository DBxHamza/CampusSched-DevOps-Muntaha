import os

import pytest
from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.support import expected_conditions as EC
from selenium.webdriver.support.ui import WebDriverWait

from conftest import BASE


@pytest.fixture
def driver():
    options = webdriver.ChromeOptions()
    options.add_argument("--headless=new")
    browser = webdriver.Remote(os.environ.get("SELENIUM_URL", "http://localhost:4444"), options=options)
    yield browser
    browser.quit()


def test_login_form_is_shown(driver):
    driver.get(f"{BASE}/login")
    wait = WebDriverWait(driver, 20)
    assert wait.until(EC.visibility_of_element_located((By.ID, "email")))
    assert driver.find_element(By.ID, "password").is_displayed()
    assert "Welcome back" in driver.page_source
