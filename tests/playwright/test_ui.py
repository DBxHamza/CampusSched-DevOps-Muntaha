import re

from playwright.sync_api import Page, expect

from conftest import BASE, EMAIL, PASSWORD, needs_login


def test_login_page_opens(page: Page):
    page.goto(f"{BASE}/login")
    expect(page.locator("#email")).to_be_visible()
    expect(page.locator("#password")).to_be_visible()


def test_empty_form_is_rejected(page: Page):
    page.goto(f"{BASE}/login")
    page.wait_for_load_state("networkidle")
    page.locator("button[type=submit]").click()
    expect(page.locator("#email-error")).to_be_visible()


@needs_login
def test_coordinator_can_sign_in(page: Page):
    page.goto(f"{BASE}/login")
    page.wait_for_load_state("networkidle")
    page.fill("#email", EMAIL)
    page.fill("#password", PASSWORD)
    page.locator("button[type=submit]").click()
    expect(page).not_to_have_url(re.compile(r"/login"), timeout=30000)
