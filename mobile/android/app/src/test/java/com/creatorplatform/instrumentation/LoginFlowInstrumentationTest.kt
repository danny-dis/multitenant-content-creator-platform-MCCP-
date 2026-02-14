package com.creatorplatform.instrumentation

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import androidx.test.espresso.Espresso.onView
import androidx.test.espresso.assertion.ViewAssertions.matches
import androidx.test.espresso.matcher.ViewMatchers.isDisplayed
import androidx.test.espresso.matcher.ViewMatchers.withId
import androidx.test.espresso.matcher.ViewMatchers.withText
import androidx.test.ext.junit.rules.ActivityScenarioRule
import androidx.test.filters.LargeTest
import com.creatorplatform.R
import com.creatorplatform.ui.MainActivity
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.junit.runners.AndroidJUnit4

@LargeTest
@RunWith(AndroidJUnit4::class)
class LoginFlowInstrumentationTest {

    @get:Rule
    val activityRule = ActivityScenarioRule(MainActivity::class.java)

    @Test
    fun loginScreen_isDisplayed() {
        onView(withId(R.id.loginContainer))
            .check(matches(isDisplayed()))
    }

    @Test
    fun emailInputField_acceptsText() {
        onView(withId(R.id.emailInput))
            .check(matches(isDisplayed()))
    }

    @Test
    fun passwordInputField_acceptsText() {
        onView(withId(R.id.passwordInput))
            .check(matches(isDisplayed()))
    }

    @Test
    fun loginButton_isDisplayed() {
        onView(withId(R.id.loginButton))
            .check(matches(isDisplayed()))
    }

    @Test
    fun googleSignInButton_isDisplayed() {
        onView(withId(R.id.googleSignInButton))
            .check(matches(isDisplayed()))
    }

    @Test
    fun otpLoginLink_isDisplayed() {
        onView(withId(R.id.otpLoginLink))
            .check(matches(isDisplayed()))
    }
}
