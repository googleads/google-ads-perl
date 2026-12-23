#!/usr/bin/perl -w
#
# Copyright 2026, Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
# This example configures account-level customer lifecycle goals (New Customer
# Acquisition, Customer Retention, and Loyalty Retention) using GoalService,
# and attaches campaign-level configurations using CampaignGoalConfigService.
#
# Prerequisites:
# - An account can have at most one Goal per lifecycle goal type, and
#   GoalService does not support removing goals. Re-running creation on an
#   account that already has a goal of that type fails with
#   GoalError.*_GOAL_ALREADY_EXISTS; query existing goals with GoogleAdsService
#   and update them instead.
# - Pass a Performance Max or Shopping campaign ID when enabling
#   -configure_retention_goal or -configure_loyalty_goal. Loyalty member
#   benefits in PLAs are not supported on Search campaigns, and Customer
#   Retention requires Customer Match user list eligibility.
# - If your account uses cross-account conversion tracking, configure
#   account-level Goal resources in the conversion manager account while
#   keeping CampaignGoalConfig resources in the client advertising account.
#   This example targets a single -customer_id for both services.

use strict;
use warnings;
use utf8;

use FindBin qw($Bin);
use lib "$Bin/../../lib";
use Google::Ads::GoogleAds::Client;
use Google::Ads::GoogleAds::Utils::FieldMasks;
use Google::Ads::GoogleAds::Utils::GoogleAdsHelper;
use Google::Ads::GoogleAds::V26::Resources::CampaignGoalConfig;
use Google::Ads::GoogleAds::V26::Resources::Goal;
use Google::Ads::GoogleAds::V26::Common::CampaignLoyaltyRetentionGoalSettings;
use
  Google::Ads::GoogleAds::V26::Common::CampaignNewCustomerAcquisitionGoalSettings;
use Google::Ads::GoogleAds::V26::Common::CampaignRetentionGoalSettings;
use
  Google::Ads::GoogleAds::V26::Common::CustomerLifecycleOptimizationValueSettings;
use Google::Ads::GoogleAds::V26::Common::LoyaltyRetentionGoal;
use Google::Ads::GoogleAds::V26::Common::NewCustomerAcquisitionGoal;
use Google::Ads::GoogleAds::V26::Common::RetentionGoal;
use Google::Ads::GoogleAds::V26::Enums::CustomerLifecycleOptimizationModeEnum;
use
  Google::Ads::GoogleAds::V26::Services::CampaignGoalConfigService::CampaignGoalConfigOperation;
use Google::Ads::GoogleAds::V26::Services::GoalService::GoalOperation;
use Google::Ads::GoogleAds::V26::Utils::ResourceNames;

use Getopt::Long qw(:config auto_help);
use Pod::Usage;
use Cwd qw(abs_path);

# The following parameter(s) should be provided to run the example. You can
# either specify these by changing the INSERT_XXX_ID_HERE values below, or on
# the command line.
#
# Parameters passed on the command line will override any parameters set in
# code.
#
# Running the example with -h will print the command line usage.
my $customer_id = "INSERT_CUSTOMER_ID_HERE";
my $campaign_id = "INSERT_CAMPAIGN_ID_HERE";
# Optional flags to also configure Customer Retention and Loyalty Retention
# goals and campaign goal configs.
my $configure_retention_goal = 0;
my $configure_loyalty_goal   = 0;

sub configure_customer_lifecycle_goals {
  my ($api_client, $customer_id, $campaign_id, $configure_retention_goal,
    $configure_loyalty_goal)
    = @_;

  my $campaign_resource_name =
    Google::Ads::GoogleAds::V26::Utils::ResourceNames::campaign($customer_id,
    $campaign_id);

  # Note: Each helper below sends a single operation so the [START]/[END]
  # snippets remain self-contained. In production code, independent
  # GoalOperation or CampaignGoalConfigOperation items can be batched into a
  # single mutate call.
  my $nca_goal_resource_name = create_nca_goal($api_client, $customer_id);
  die "Failed to create New Customer Acquisition goal.\n"
    unless defined $nca_goal_resource_name;
  update_nca_goal($api_client, $customer_id, $nca_goal_resource_name);
  create_campaign_nca_config($api_client, $customer_id,
    $nca_goal_resource_name, $campaign_resource_name);

  if ($configure_retention_goal) {
    my $retention_goal_resource_name =
      create_retention_goal($api_client, $customer_id);
    die "Failed to create Customer Retention goal.\n"
      unless defined $retention_goal_resource_name;
    create_campaign_retention_config($api_client, $customer_id,
      $retention_goal_resource_name, $campaign_resource_name);
  }

  if ($configure_loyalty_goal) {
    my $loyalty_goal_resource_name =
      create_loyalty_retention_goal($api_client, $customer_id);
    die "Failed to create Loyalty Retention goal.\n"
      unless defined $loyalty_goal_resource_name;
    create_campaign_loyalty_retention_config($api_client, $customer_id,
      $loyalty_goal_resource_name, $campaign_resource_name);
  }

  return 1;
}

# Creates an account-level New Customer Acquisition (NCA) goal.
# [START create_nca_goal]
sub create_nca_goal {
  my ($api_client, $customer_id) = @_;

  # Do not set goalType; it is output-only and inferred from the goalSettings
  # field that you populate.
  my $goal = Google::Ads::GoogleAds::V26::Resources::Goal->new({
      newCustomerAcquisitionGoalSettings =>
        Google::Ads::GoogleAds::V26::Common::NewCustomerAcquisitionGoal->new({
          valueSettings =>
            Google::Ads::GoogleAds::V26::Common::CustomerLifecycleOptimizationValueSettings
            ->new({
              additionalValue => 50.0,
              # High lifetime value must be greater than additionalValue.
              additionalHighLifetimeValue => 100.0
            })})});

  my $goal_operation =
    Google::Ads::GoogleAds::V26::Services::GoalService::GoalOperation->new(
    {create => $goal});

  my $response = $api_client->GoalService()->mutate({
    customerId => $customer_id,
    operations => [$goal_operation]});

  my $resource_name = $response->{results}[0]{resourceName};
  printf "Created New Customer Acquisition goal: '%s'.\n", $resource_name;
  return $resource_name;
}
# [END create_nca_goal]

# Updates value settings on an existing New Customer Acquisition goal.
# [START update_nca_goal]
sub update_nca_goal {
  my ($api_client, $customer_id, $goal_resource_name) = @_;

  my $goal = Google::Ads::GoogleAds::V26::Resources::Goal->new({
      resourceName                       => $goal_resource_name,
      newCustomerAcquisitionGoalSettings =>
        Google::Ads::GoogleAds::V26::Common::NewCustomerAcquisitionGoal->new({
          valueSettings =>
            Google::Ads::GoogleAds::V26::Common::CustomerLifecycleOptimizationValueSettings
            ->new({
              additionalValue             => 55.0,
              additionalHighLifetimeValue => 110.0
            })})});

  my $goal_operation =
    Google::Ads::GoogleAds::V26::Services::GoalService::GoalOperation->new({
      update     => $goal,
      updateMask => all_set_fields_of($goal)});

  my $response = $api_client->GoalService()->mutate({
    customerId => $customer_id,
    operations => [$goal_operation]});

  my $resource_name = $response->{results}[0]{resourceName};
  printf "Updated New Customer Acquisition goal: '%s'.\n", $resource_name;
  return $resource_name;
}
# [END update_nca_goal]

# Creates an account-level Customer Retention goal.
# [START create_retention_goal]
sub create_retention_goal {
  my ($api_client, $customer_id) = @_;

  # Do not set goalType; it is output-only and inferred from
  # retentionGoalSettings.
  my $goal = Google::Ads::GoogleAds::V26::Resources::Goal->new({
      retentionGoalSettings =>
        Google::Ads::GoogleAds::V26::Common::RetentionGoal->new({
          valueSettings =>
            Google::Ads::GoogleAds::V26::Common::CustomerLifecycleOptimizationValueSettings
            ->new({
              additionalValue => 50.0,
              # High lifetime value must be greater than additionalValue.
              additionalHighLifetimeValue => 100.0
            })})});

  my $goal_operation =
    Google::Ads::GoogleAds::V26::Services::GoalService::GoalOperation->new(
    {create => $goal});

  my $response = $api_client->GoalService()->mutate({
    customerId => $customer_id,
    operations => [$goal_operation]});

  my $resource_name = $response->{results}[0]{resourceName};
  printf "Created Customer Retention goal: '%s'.\n", $resource_name;
  return $resource_name;
}
# [END create_retention_goal]

# Creates an account-level Loyalty Retention goal.
# [START create_loyalty_retention_goal]
sub create_loyalty_retention_goal {
  my ($api_client, $customer_id) = @_;

  # Do not set goalType; it is output-only and inferred from
  # loyaltyRetentionGoalSettings.
  my $goal = Google::Ads::GoogleAds::V26::Resources::Goal->new({
      loyaltyRetentionGoalSettings =>
        Google::Ads::GoogleAds::V26::Common::LoyaltyRetentionGoal->new({
          valueSettings =>
            Google::Ads::GoogleAds::V26::Common::CustomerLifecycleOptimizationValueSettings
            ->new({valueMultiplier => 1.5})})});

  my $goal_operation =
    Google::Ads::GoogleAds::V26::Services::GoalService::GoalOperation->new(
    {create => $goal});

  my $response = $api_client->GoalService()->mutate({
    customerId => $customer_id,
    operations => [$goal_operation]});

  my $resource_name = $response->{results}[0]{resourceName};
  printf "Created Loyalty Retention goal: '%s'.\n", $resource_name;
  return $resource_name;
}
# [END create_loyalty_retention_goal]

# Creates a CampaignGoalConfig for New Customer Acquisition (NCA).
# [START create_campaign_nca_config]
sub create_campaign_nca_config {
  my ($api_client, $customer_id, $goal_resource_name, $campaign_resource_name)
    = @_;

  my $goal_config =
    Google::Ads::GoogleAds::V26::Resources::CampaignGoalConfig->new({
      campaign                               => $campaign_resource_name,
      goal                                   => $goal_resource_name,
      campaignNewCustomerAcquisitionSettings =>
        Google::Ads::GoogleAds::V26::Common::CampaignNewCustomerAcquisitionGoalSettings
        ->new({
          # Set the target option to target both new and existing customers.
          targetOption =>
            Google::Ads::GoogleAds::V26::Enums::CustomerLifecycleOptimizationModeEnum::TARGET_ALL,
          # Optionally override value settings. Set only additionalValue so
          # this configuration works across all eligible campaign types.
          valueSettingsOverride =>
            Google::Ads::GoogleAds::V26::Common::CustomerLifecycleOptimizationValueSettings
            ->new({additionalValue => 60.0})})});

  my $operation =
    Google::Ads::GoogleAds::V26::Services::CampaignGoalConfigService::CampaignGoalConfigOperation
    ->new({create => $goal_config});

  my $response = $api_client->CampaignGoalConfigService()->mutate({
    customerId => $customer_id,
    operations => [$operation]});

  my $resource_name = $response->{results}[0]{resourceName};
  printf "Created campaign NCA goal config: '%s'.\n", $resource_name;
  return $resource_name;
}
# [END create_campaign_nca_config]

# Creates a CampaignGoalConfig for Customer Retention.
# [START create_campaign_retention_config]
sub create_campaign_retention_config {
  my ($api_client, $customer_id, $goal_resource_name, $campaign_resource_name)
    = @_;

  my $goal_config =
    Google::Ads::GoogleAds::V26::Resources::CampaignGoalConfig->new({
      campaign                  => $campaign_resource_name,
      goal                      => $goal_resource_name,
      campaignRetentionSettings =>
        Google::Ads::GoogleAds::V26::Common::CampaignRetentionGoalSettings->new(
        {
          # Defaults to TARGET_ALL. Setting TARGET_SPECIFIC (retention-only
          # mode) requires allowlist access, disallows value overrides, and
          # cannot be combined with NCA or Loyalty Retention value configs on
          # the same campaign.
          targetOption =>
            Google::Ads::GoogleAds::V26::Enums::CustomerLifecycleOptimizationModeEnum::TARGET_ALL
        })});

  my $operation =
    Google::Ads::GoogleAds::V26::Services::CampaignGoalConfigService::CampaignGoalConfigOperation
    ->new({create => $goal_config});

  my $response = $api_client->CampaignGoalConfigService()->mutate({
    customerId => $customer_id,
    operations => [$operation]});

  my $resource_name = $response->{results}[0]{resourceName};
  printf "Created campaign retention goal config: '%s'.\n", $resource_name;
  return $resource_name;
}
# [END create_campaign_retention_config]

# Creates a CampaignGoalConfig for Loyalty Retention.
# [START create_campaign_loyalty_retention_config]
sub create_campaign_loyalty_retention_config {
  my ($api_client, $customer_id, $goal_resource_name, $campaign_resource_name)
    = @_;

  my $goal_config =
    Google::Ads::GoogleAds::V26::Resources::CampaignGoalConfig->new({
      campaign                         => $campaign_resource_name,
      goal                             => $goal_resource_name,
      campaignLoyaltyRetentionSettings =>
        Google::Ads::GoogleAds::V26::Common::CampaignLoyaltyRetentionGoalSettings
        ->new({
          # Enable bid adjustments and targeted loyalty benefits in PLAs.
          # Note: showTargetedLoyaltyMemberBenefitsInPla is supported for
          # Performance Max and Shopping campaigns, not Search campaigns.
          enableBidAdjustmentsForLoyaltyMembers  => "true",
          showTargetedLoyaltyMemberBenefitsInPla => "true"
        })});

  my $operation =
    Google::Ads::GoogleAds::V26::Services::CampaignGoalConfigService::CampaignGoalConfigOperation
    ->new({create => $goal_config});

  my $response = $api_client->CampaignGoalConfigService()->mutate({
    customerId => $customer_id,
    operations => [$operation]});

  my $resource_name = $response->{results}[0]{resourceName};
  printf "Created campaign loyalty retention goal config: '%s'.\n",
    $resource_name;
  return $resource_name;
}
# [END create_campaign_loyalty_retention_config]

# Don't run the example if the file is being included.
if (abs_path($0) ne abs_path(__FILE__)) {
  return 1;
}

# Get Google Ads Client, credentials will be read from ~/googleads.properties.
my $api_client = Google::Ads::GoogleAds::Client->new();

# By default examples are set to die on any server returned fault.
$api_client->set_die_on_faults(1);

# Parameters passed on the command line will override any parameters set in
# code.
GetOptions(
  "customer_id=s"             => \$customer_id,
  "campaign_id=i"             => \$campaign_id,
  "configure_retention_goal!" => \$configure_retention_goal,
  "configure_loyalty_goal!"   => \$configure_loyalty_goal
) or pod2usage(2);

# Print the help message if the parameters are not initialized in the code nor
# in the command line.
pod2usage(2) if not check_params($customer_id, $campaign_id);

# Call the example.
configure_customer_lifecycle_goals($api_client, $customer_id =~ s/-//gr,
  $campaign_id, $configure_retention_goal, $configure_loyalty_goal);

=pod

=head1 NAME

configure_customer_lifecycle_goals

=head1 DESCRIPTION

This example configures account-level customer lifecycle goals (New Customer
Acquisition, Customer Retention, and Loyalty Retention) using GoalService, and
attaches campaign-level configurations using CampaignGoalConfigService.

Each account allows at most one Goal per lifecycle type (and GoalService does
not support removing goals), so re-running creation fails with
GoalError.*_GOAL_ALREADY_EXISTS. Use a Performance Max or Shopping campaign
when enabling retention or loyalty configs, and configure account-level Goal
resources in the conversion manager account if using cross-account conversion
tracking.

=head1 SYNOPSIS

configure_customer_lifecycle_goals.pl [options]

    -help                       Show the help message.
    -customer_id                The Google Ads customer ID.
    -campaign_id                The ID of a supported campaign (for example,
                                Performance Max or Shopping) to attach the
                                lifecycle goal config to.
    -configure_retention_goal   [optional] Boolean flag (no value) to also
                                configure a Customer Retention goal and
                                campaign config.
    -configure_loyalty_goal     [optional] Boolean flag (no value) to also
                                configure a Loyalty Retention goal and
                                campaign config (requires a Performance Max or
                                Shopping campaign for PLA benefits).

=cut
