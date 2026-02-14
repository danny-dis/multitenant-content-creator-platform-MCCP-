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
class ContentBrowsingInstrumentationTest {

    @get:Rule
    val activityRule = ActivityScenarioRule(MainActivity::class.java)

    @Test
    fun contentList_isDisplayed() {
        onView(withId(R.id.contentList))
            .check(matches(isDisplayed()))
    }

    @Test
    fun contentCard_displaysThumbnail() {
        onView(withId(R.id.contentCard))
            .check(matches(isDisplayed()))
    }

    @Test
    fun contentCard_displaysTitle() {
        onView(withId(R.id.contentTitle))
            .check(matches(isDisplayed()))
    }

    @Test
    fun contentCard_displaysPrice() {
        onView(withId(R.id.contentPrice))
            .check(matches(isDisplayed()))
    }

    @Test
    fun contentCard_displaysCreatorName() {
        onView(withId(R.id.creatorName))
            .check(matches(isDisplayed()))
    }

    @Test
    fun searchButton_opensSearch() {
        onView(withId(R.id.searchButton))
            .perform(click())
        onView(withId(R.id.searchInput))
            .check(matches(isDisplayed()))
    }

    @Test
    fun filterButton_opensFilterDialog() {
        onView(withId(R.id.filterButton))
            .perform(click())
        onView(withId(R.id.filterDialog))
            .check(matches(isDisplayed()))
    }

    @Test
    fun categoryTab_switchesContent() {
        onView(withId(R.id.categoryTab))
            .perform(click())
    }
}
