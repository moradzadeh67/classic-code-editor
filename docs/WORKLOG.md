# دفتر کار مدل‌ها

فقط ناظر (Claude) این فایل را می‌نویسد. بعد از هر واگذاری و هر گزارش به‌روز می‌شود.
قبل از دادن کار به هر مدل، جدول «دست چه کسی است» خوانده می‌شود.

## دست چه کسی است (الان)

| مدل | تسک | فایل‌های رزرو | وضعیت |
|---|---|---|---|
| DeepSeek v4.1 Flash 1214 (OpenRouter) | T5.3 تابع خالص شرط و تست (جلسهٔ M) | `utils/breakpoint_condition.dart`، `test/utils/breakpoint_condition_test.dart` | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| Haiku (زیرعامل) | T5.3 قرارداد، موتورها و رابط کاربری | مدل، دیباگرها، `code_editor_panel.dart`، `breakpoints_panel.dart`، `breakpoint_condition_dialog.dart` | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| DeepSeek v4.1 Flash 1214 (OpenRouter) | T5.1 parser گزارش sanitizer و تست (جلسهٔ L) | `utils/sanitizer_report.dart`، `test/utils/sanitizer_report_test.dart` | تمام شد؛ Claude اولویت ASan را اصلاح کرد، فایل‌ها آزادند |
| Haiku (زیرعامل) | T5.1 اجرا، منو و نوار Console | `language_runner_service.dart`، `retro_menu_bar.dart`، `ide_shell.dart`، `panel_layout.dart`، `console_panel.dart` | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| Haiku (همان زیرعامل) | T5.2 پرش از Call Stack | دیباگرها، `call_stack_panel.dart`، `debugger_sidebar.dart`، `panel_layout.dart`، `ide_shell.dart`، `live_values_controller.dart` | تمام شد؛ Claude دو ایراد را اصلاح کرد، فایل‌ها آزادند |
| DeepSeek v4.1 Flash 1214 (OpenRouter) | T4.4/T4.5 تابع‌های خالص و تست parser | `c_heap_calls.dart`، `struct_layout.dart`، `struct_layout_test.dart` | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| Haiku (زیرعامل) | T4.4/T4.5 سرویس و پنل | `chip_memory_service.dart`، `memory_panel.dart`، `memory_sections.dart` | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| DeepSeek v4.1 Flash 1214 (OpenRouter) | T4.3 تابع‌های خالص (جلسهٔ K) | `utils/c_source_strip.dart`، `utils/chip_symbols.dart` | دو فایل کامل نوشته شد؛ فرایند گیر کرد و متوقف شد؛ بررسی شد، فایل‌ها آزادند |
| Haiku (زیرعامل) | T4.3 فهرست در تب Memory و پرش به سطر | `chip_memory_service.dart`، `memory_panel.dart`، `panel_layout.dart`، `ide_shell.dart` | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| DeepSeek v4.1 Flash | T4.1 مدل و parser (جلسهٔ J) | `chip_profile.dart`، `chip_output_parser.dart` و تستش | تمام شد (بار اول `Model unavailable`، بار دوم موفق)؛ بررسی شد |
| Haiku (زیرعامل) | T4.1 سرویس ساخت | `chip_memory_service.dart` | تمام شد؛ Claude چهار ایراد را اصلاح کرد |
| Haiku (زیرعامل) | T4.2 تب Memory | `memory_panel.dart`، `panel_layout.dart`، `ide_shell.dart`، `editor_settings_service.dart` | تمام شد (دو Haiku)؛ بررسی و تست شد، فایل‌ها آزادند |
| Haiku (زیرعامل) | دکمهٔ پین | `window_pin_service.dart`، نوار ابزار، `MainFlutterWindow.swift` | تمام شد؛ diff خوانده و build شد، فایل‌ها آزادند |
| DeepSeek v4.1 Flash 1214 (OpenRouter) | T3.4 بازبینی پنل، قرارداد و تست (فقط‌خواندنی) | هیچ | تمام شد؛ ایرادی پیدا نکرد |
| Haiku (زیرعامل) | T3.4 قرارداد (جلسهٔ I) | `debugger_models.dart`، `base_debugger.dart`، `bytes_service.dart` | تمام شد؛ diff خوانده شد، فایل‌ها آزادند |
| Haiku (زیرعامل) | T3.4 موتور lldb | `c_debugger.dart`، `debugger_snapshot.dart`، `asm_debugger.dart` | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| Haiku (زیرعامل) | T3.4 پنل و اتصال | `byte_view.dart`، `bytes_panel.dart`، `debugger_sidebar.dart`، `panel_layout.dart`، `ide_shell.dart` | تمام شد؛ diff خوانده شد، فایل‌ها آزادند |
| Haiku (زیرعامل) | T3.4 تست واقعی | `test/integration/c_bytes_real_test.dart` | نوشته شد؛ هنوز اجرا نشده |
| Haiku (زیرعامل) | T3.3 موتور C/C++ | `c_debugger.dart` | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| Haiku (زیرعامل) | T3.3 موتور Python | `python_debugger.dart` | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| Haiku (زیرعامل) | T3.3 موتور Dart | `dart_debugger.dart`، `vm_service_client.dart` | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| Haiku (زیرعامل) | T3.3 تب Watch | `watch_panel.dart`، `panel_layout.dart`، `ide_shell.dart` | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| DeepSeek v4.1 Flash | T3.3 مرحلهٔ ۱ (جلسهٔ H) | `debugger_models.dart`، `base_debugger.dart`، `debugger_snapshot.dart`، `watch_expression.dart`، `watch_service.dart` | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| Haiku (زیرعامل) | T1.5 | `code_editor_panel.dart`، `editor_metrics.dart` | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| DeepSeek 1214 (OpenRouter) | تابع‌های T3.2/T3.5 | `utils/number_format.dart` و تستش | تمام شد؛ در بازبینی مستقل بررسی شد (ایرادی نبود)، فایل‌ها آزادند |
| DeepSeek v4.1 Flash | T3.1 (جلسهٔ G) | `debugger_models.dart`، `debugger_snapshot.dart`، `c_debugger.dart`، `python_debugger.dart`، `dart_debugger.dart`، `dart_value_format.dart` | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| DeepSeek v4.1 Flash | T3.2 (جلسهٔ G) | `debugger/live_values_*`، `editor_settings_service.dart` | تمام شد؛ بررسی شد، فایل‌ها آزادند |
| DeepSeek v4.1 Flash | T3.5 (جلسهٔ G) | پنجرهٔ مبدل، `retro_menu_bar.dart`، `retro_toolbar.dart` | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| DeepSeek v4.1 Flash | T2.8 (OpenRouter 1214) | `debugger_sidebar.dart`، `registers_panel.dart`، `base_debugger.dart`، `asm_debugger.dart`، `live_values_controller.dart` | تمام شد (OpenRouter 1214)؛ بررسی و تست شد، فایل‌ها آزادند |
| DeepSeek v4.1 Flash | T2.6 (جلسهٔ F) | `live_values_controller.dart`، `live_values_panel.dart`، `theme_service.dart`، تست پنل | تمام شد (OpenRouter 1214)؛ diff خوانده شد، فایل‌ها آزادند |
| DeepSeek v4.1 Flash | T2.7 (موازی) | `dart_debugger.dart`، `dart_value_format.dart`، تست دیباگر Dart | تمام شد (OpenRouter 1214)؛ بررسی و تست شد، فایل‌ها آزادند |
| DeepSeek v4.1 Flash | T2.5 (جلسهٔ E) | `debugger/live_values_*`، `panel_layout.dart`، `ide_shell.dart` | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| DeepSeek v4.1 Flash | T2.3 (جلسهٔ D) | `panel_text.dart`، `theme_service.dart`، تست کنتراست | تمام شد؛ diff خوانده شد |
| DeepSeek v4.1 Flash | T2.4 | پنل‌ها (`debugger/`، diagnostics، console، terminal، git، منوی زبان) | تمام شد؛ بررسی و تست شد، فایل‌ها آزادند |
| Claude | کامیت و پوش جلسهٔ B به دستور شما (بدون `windows/`) | — | — |
| شما | T1.4 درست کار کرد و عددها با شکستن خطوط هم‌تراز ماندند | — | در برنامه |
| Claude | پایان جلسهٔ B: همهٔ تست‌ها گذشتند (۱۰۴۷ موفق، ۱۸ رد‌شده؛ animate واقعی ۵ موفق) | `TASKS.md` | بله |
| DeepSeek Flash | T1.4 جداکنندهٔ دیباگر | `panel_layout.dart`، `debugger_sidebar.dart` | diff خوانده شد، `analyze` تمیز؛ دستی مانده |
| شما | T1.2 در برنامهٔ واقعی درست بود (`str`، `NULL`، اشاره‌گر خام) | — | اسکرین‌شات |
| Claude | T1.1 علت‌یابی | `lib/ui/editor/`، `lib/utils/wrap_indent.dart` | منتظر اسکرین‌شات و فایل از شما |
| DeepSeek Flash | T1.2 و T1.3 | — (آزاد شد) | کد بررسی شد؛ تست دستی مانده |
| DeepSeek Flash | T1.4 | `panel_layout.dart`، `debugger_sidebar.dart` | تمام شد؛ کد بررسی شد، فایل‌ها آزادند |

## تغییرات (جدیدترین بالا) — 2026-12-30

| مدل | چه شد | فایل‌ها | بررسی‌شده؟ |
|---|---|---|---|
| Claude | T5.4 (۲۰۲۶-۱۲-۳۱): بازبینی و مستندات؛ ایراد شمارهٔ فریم در Call Stack پیدا شد | `AGENTS.md`، `ARCHITECTURE.md`، `README.md`، `docs/DEBUGGING.md` | `analyze`، ۱۱۳۸ تست و ۳۳ رد‌شده، ۱۶ فایل تست واقعی |
| DeepSeek + Haiku + Claude | T5.3 (۲۰۲۶-۱۲-۳۱): نقطهٔ توقف شرطی؛ Claude سطر دوم پنل را ساخت | دیباگرها، `breakpoint_condition*`، گاتر و پنل | `analyze`، کل تست‌ها، تست‌های واقعی، build، اسکرین‌شات `t53_*`؛ تست دستی مانده |
| DeepSeek + Haiku + Claude | T4.4 و T4.5 (۲۰۲۶-۱۲-۳۱)؛ Claude چهار ایراد را اصلاح کرد (عضو پرانتزدار، struct تعریف‌نشده، class دارای virtual، نام `cpp)`) | `memory_sections.dart`، سرویس، `utils/` | `analyze`، کل تست‌ها، تست واقعی، آزمایش موقت پنل، build؛ کامیت شد |
| DeepSeek + Haiku + Claude | T4.3 (۲۰۲۶-۱۲-۳۱) و ظاهر تب Memory؛ Claude راهنمای `const`/`PROGMEM` را به فایل‌های C محدود کرد | `c_source_strip.dart`، `chip_symbols.dart`، `memory_panel.dart`، `memory_style.dart`، سرویس و شل | `analyze`، کل تست‌ها، تست واقعی، آزمایش موقت پنل، build؛ تست دستی مانده |
| DeepSeek + Haiku + Claude | جلسهٔ J: T4.1، T4.2 و ATmega32 | `chip_*`، `memory_*`، `panel_layout.dart`، تنظیمات | `analyze`، کل تست‌ها، تست واقعی سه تراشه، build، اسکرین‌شات `t42_*`؛ تست دستی مانده |
| Haiku + Claude | دکمهٔ پین پنجره | `window_pin_service.dart`، نوار ابزار، Swift، `TASKS.md` | `analyze`، تست‌های نوار ابزار، build؛ تست دستی مانده |
| Haiku (۶ کار) + DeepSeek + Claude | جلسهٔ I (T3.4): تب Bytes؛ Claude انتظارهای غلط تست واقعی را اصلاح کرد؛ چیدمان عرض ۲۲۰ اصلاح شد | `bytes_*`، `byte_view.dart`، `c_debugger.dart`، سایدبار، `TASKS.md`، `AGENTS.md` | `analyze`، کل تست‌ها، تست‌های واقعی، اسکرین‌شات `build/panel_shots/t34_*` |
| Haiku (۲ زیرعامل) + Claude | دکمهٔ مبدل به شکل نشانگر در ردیف تب‌های پایین؛ کوتاه‌کردن تست اعداد و حذف تست عکس Watch | `base_converter_gauge.dart`، `retro_toolbar.dart`، `panel_layout.dart`، تست‌ها | `analyze` و کل تست‌ها؛ اسکرین‌شات مرور شد |
| Claude | پایان جلسهٔ H: دو ایراد بررسی انتساب (`u8'a'` و `=>` در Dart) اصلاح شد؛ `analyze` تمیز، ۱۱۳۲ موفق و ۲۱ رد‌شده، تست واقعی C/Python/Dart و Animate موفق | `watch_expression.dart` و تستش | بله |
| Haiku (۴ زیرعامل موازی) | T3.3: موتورهای C/C++، Python، Dart و تب Watch | دیباگرها، `vm_service_client.dart`، `watch_panel.dart`، `panel_layout.dart`، `ide_shell.dart` | گزارش‌ها و بخشی از diff (شل و پنل) مرور شد؛ تست‌ها اجرا شد |
| Haiku (زیرعامل) | T1.5: عرض ستون و فلش روی نقطه | `code_editor_panel.dart`، `editor_metrics.dart` و دو تست | diff نسخهٔ اول و یک اسکرین‌شات دیده شد؛ تست‌ها اجرا شد |
| DeepSeek v4.1 Flash 1214 (OpenRouter) | T3.3 مرحلهٔ ۱: قرارداد، مدل، بررسی انتساب، `WatchService` | `base_debugger.dart`، `watch_expression.dart`، `watch_service.dart` | diff خوانده شد |
| Claude | پایان جلسهٔ G: `analyze` تمیز، ۱۰۹۲ موفق و ۱۸ رد‌شده، Animate واقعی ۵ موفق | — | بله |
| DeepSeek v4.1 Flash 1214 (OpenRouter) | T3.5: پنجرهٔ مبدل مبنا، منوی Tools و دکمهٔ `0x`؛ نوار ابزار در پنجرهٔ باریک اسکرول می‌شود | `base_converter_dialog.dart`، `retro_toolbar.dart`، `retro_menu_bar.dart` | diff خوانده شد؛ اسکرین‌شات‌های `build/panel_shots/t35_*` |
| DeepSeek v4.1 Flash 1214 (OpenRouter) | T3.2: کلید DEC/HEX/BIN و نمای بیت | `debugger/live_values_*`، `editor_settings_service.dart` | diff خوانده شد؛ `analyze` تمیز، اسکرین‌شات‌های `build/panel_shots/t32_*` |
| DeepSeek v4.1 Flash 1214 (OpenRouter) + Claude | T3.1: `raw`، `size`، `signed`؛ Claude عدد خام `bool` و `enum` را حذف کرد | مدل‌ها و سه دیباگر | diff خوانده شد؛ با lldb و Python واقعی آزمایش شد |
| DeepSeek v4.1 Flash 1214 (OpenRouter) | T1.8: ثبت نقطهٔ توقف Dart بعد از آماده‌شدن isolate | `dart_debugger.dart` | diff خوانده شد؛ با VM واقعی آزمایش شد |
| DeepSeek v4.1 Flash 1214 (OpenRouter) + Claude | جلسهٔ F (T2.6 تا T2.8). Claude دو ایراد بازبینی را اصلاح کرد: لیست‌های typed به شکل `[...]` و نام داخلی نوع‌ها در Dart؛ و تب پیش‌فرض سایدبار هنگام عوض‌شدن زبان | `debugger/`، `dart_debugger.dart`، `dart_value_format.dart`، `theme_service.dart` | diff خوانده شد؛ `analyze` تمیز، ۱۰۵۲ موفق و ۱۸ رد‌شده، Animate واقعی ۵ موفق |
| DeepSeek v4.1 Flash + Claude | جلسهٔ E: Live Values چسبیده یا شناور؛ Claude جای پیش‌فرض پنجره در پنجرهٔ کوتاه را اصلاح کرد (روی نوار ابزار می‌افتاد) | `live_values_dock.dart` (تازه)، `live_values_controller.dart`، `live_values_panel.dart`، `panel_layout.dart`، `ide_shell.dart` | diff خوانده شد؛ `analyze` تمیز، ۱۰۴۷ موفق و ۱۸ رد‌شده، Animate واقعی ۵ موفق، اسکرین‌شات‌های `build/panel_shots/t25_*` |
| DeepSeek v4.1 Flash (`opencode run … </dev/null`) | جلسهٔ D: استاندارد متن پنل‌ها و اعمال آن؛ سه ایراد بازبینی هم اصلاح شد (رنگ وضعیت git، سربرگ Console، عنوان Diagnostics) | `panel_text.dart`، `theme_service.dart`، پنل‌ها | diff خوانده شد؛ `analyze` تمیز، ۱۰۴۴ موفق و ۱۸ رد‌شده، Animate واقعی ۵ موفق، اسکرین‌شات چهار تم |
| DeepSeek v4.1 Flash (از طریق `opencode run`) + Claude | جلسهٔ C تمام شد؛ جابه‌جایی فایل‌ها به سطل زباله با Claude | کانفیگ، `lib/ui/shell/`، `debugger_models.dart`، `AGENTS.md`، `README.md` | diff خوانده شد؛ `analyze` تمیز، ۱۰۴۳ تست موفق و ۱۸ رد‌شده، Animate واقعی ۵ موفق، build موفق |
| DeepSeek | T1.6: نشانهٔ توقف وسط سطر هم پذیرفته می‌شود | `c_debugger.dart`، `asm_debugger.dart`، `python_debugger.dart` | diff خوانده شد، `analyze` تمیز، آزمایش موقت C و Python درست؛ تست دستی و کل تست‌ها مانده |
| Claude | پرامت T1.6 و جلسهٔ C برای DeepSeek (اول T1.6؛ جلسهٔ C بعد از بررسی آن) | `docs/prompts/t1_6_deepseek.md`، `session_c_deepseek.md` | کد تغییر نکرده |
| Claude | T1.1: ادیتور تنها با Monaco 16، عرض ۲۶۰ تا ۷۶۰: خطا دیده نشد (بدون سایدبار و نشست دیباگ) | اسکریپت موقت، پاک شد | بله |
| DeepSeek Flash | T1.2 متن `char *`، T1.3 منوی Run | `c_debugger.dart`، `ide_shell.dart`، `retro_menu_bar.dart` | diff خوانده شد، `analyze` تمیز؛ دستی و تست‌ها اجرا نشده |
| Haiku | T1.1: علت را ثابت نکرد و «سطر خالی» قبلی را پس گرفت (اندازه‌گیری غلط) | فقط فایل‌های موقت، پاک شدند | `git status` بررسی شد |
| Claude | دفتر کار ساخته شد | `docs/WORKLOG.md` | — |
| Claude | پرامت T1.2 و T1.3 برای DeepSeek | `docs/prompts/session_b_deepseek.md` | کد هنوز تغییر نکرده |
| Claude | T3.5 (مبدل مبنا) و قاعدهٔ کم‌تست | `docs/EMBEDDED_DEBUG_PLAN.md`، `docs/PROGRESS.md` | — |
| Haiku | T1.1: سطر خالی در برنامهٔ واقعی (**پس گرفته شد**) | فقط فایل‌های موقت، پاک شدند | ادعا دوباره اجرا نشده؛ علت ثابت نشده |
| Haiku | T1.1: در محیط تست فقط `{` تنها دیده شد | فقط فایل موقت، پاک شد | `git status` بررسی شد |

**T1.2 تا T1.4 کامیت شده‌اند.**
