import 'package:flutter/material.dart';
import 'package:life_app/models/community_challenge.dart';

IconData communityTemplateIcon(ChallengeTemplate template) {
  switch (template) {
    case ChallengeTemplate.focusSprint:
      return Icons.bolt;
    case ChallengeTemplate.restReset:
      return Icons.self_improvement;
    case ChallengeTemplate.sleepWindDown:
      return Icons.nightlight_round;
  }
}

String communityTemplateNameKey(ChallengeTemplate template) {
  switch (template) {
    case ChallengeTemplate.focusSprint:
      return 'community_template_focus';
    case ChallengeTemplate.restReset:
      return 'community_template_rest';
    case ChallengeTemplate.sleepWindDown:
      return 'community_template_sleep';
  }
}

String communityPrivacyLabelKey(ChallengePrivacy privacy) {
  switch (privacy) {
    case ChallengePrivacy.private:
      return 'community_privacy_private';
    case ChallengePrivacy.codeInvite:
      return 'community_privacy_code';
    case ChallengePrivacy.public:
      return 'community_privacy_public';
  }
}

String safeCommunityDisplayName(String raw) {
  final trimmed = raw.trim();
  return trimmed.isEmpty ? 'Unknown' : trimmed;
}
