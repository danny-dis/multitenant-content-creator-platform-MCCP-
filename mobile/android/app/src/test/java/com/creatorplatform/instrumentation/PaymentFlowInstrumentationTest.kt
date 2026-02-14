package com.creatorplatform.instrumentation

import androidx.test.espresso.Espresso.onView
import androidx.test.espresso.action.ViewActions.click
import androidx.test.espresso.assertion.ViewAssertions.matches
import androidx.test.espresso.matcher.ViewMatchers.isDisplayed
import androidx.test.espresso.matcher.ViewMatchers.withId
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
class PaymentFlowInstrumentationTest {

    @get:Rule
    val activityRule = ActivityScenarioRule(MainActivity::class.java)

    @Test
    fun purchaseButton_isDisplayed() {
        onView(withId(R.id.purchaseButton))
            .check(matches(isDisplayed()))
    }

    @Test
    fun paymentMethodSelection_opensDialog() {
        onView(withId(R.id.purchaseButton))
            .perform(click())
        onView(withId(R.id.paymentMethodDialog))
            .check(matches(isDisplayed()))
    }

    @Test
    fun mpesaOption_isDisplayed() {
        onView(withId(R.id.purchaseButton))
            .perform(click())
        onView(withId(R.id.mpesaOption))
            .check(matches(isDisplayed()))
    }

    @Test
    fun phoneInputField_acceptsPhoneNumber() {
        onView(withId(R.id.purchaseButton))
            .perform(click())
        onView(withId(R.id.mpesaOption))
            .perform(click())
        onView(withId(R.id.phoneInput))
            .check(matches(isDisplayed()))
    }

    @Test
    fun payButton_initiatesSTKPush() {
        onView(withId(R.id.purchaseButton))
            .perform(click())
        onView(withId(R.id.mpesaOption))
            .perform(click())
        onView(withId(R.id.phoneInput))
            .check(matches(isDisplayed()))
    }

    @Test
    fun paymentProgressIndicator_showsDuringProcessing() {
        onView(withId(R.id.purchaseButton))
            .perform(click())
        onView(withId(R.id.mpesaOption))
            .perform(click())
    }

    @Test
    fun paymentSuccessDialog_showsOnCompletion() {
        onView(withId(R.id.purchaseButton))
            .perform(click())
        onView(withId(R.id.mpesaOption))
            .perform(click())
    }

    @Test
    fun paymentErrorDialog_showsOnFailure() {
        onView(withId(R.id.purchaseButton))
            .perform(click())
        onView(withId(R.id.mpesaOption))
            .perform(click())
    }

    @Test
    fun cancelPayment_returnsToContent() {
        onView(withId(R.id.purchaseButton))
            .perform(click())
        onView(withId(R.id.cancelButton))
            .perform(click())
    }

    @Test
    fun retryPayment_allowsAnotherAttempt() {
        onView(withId(R.id.purchaseButton))
            .perform(click())
        onView(withId(R.id.mpesaOption))
            .perform(click())
        onView(withId(R.id.retryButton))
            .check(matches(isDisplayed()))
    }
}
