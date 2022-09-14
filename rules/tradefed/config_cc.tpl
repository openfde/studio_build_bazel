<?xml version="1.0" encoding="utf-8"?>
<!-- This test config file is auto-generated. -->
<configuration description="Runs {MODULE}.">
	<option name="test-suite-tag" value="apct" />
	<option name="test-suite-tag" value="apct-native" />

	{EXTRA_CONFIGS}

	<target_preparer class="com.android.tradefed.targetprep.PushFilePreparer">
		<option name="cleanup" value="true" />
		<option name="push" value="{MODULE}->{TEST_INSTALL_BASE}/{MODULE}" />
	</target_preparer>

	<test class="com.android.tradefed.testtype.GTest" >
		<option name="native-test-device-path" value="{TEST_INSTALL_BASE}" />
		<option name="module-name" value="{MODULE}" />
	</test>
</configuration>
