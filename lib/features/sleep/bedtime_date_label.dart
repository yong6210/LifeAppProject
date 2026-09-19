import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

String bedtimeDateLabel(BuildContext context, DateTime value) => DateFormat(
        'M/d (EEE) HH:mm', Localizations.localeOf(context).toLanguageTag())
    .format(value.toLocal());
