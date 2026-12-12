// ignore_for_file: prefer_const_constructors

import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart'; // للترجمة
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:flutter/foundation.dart';
import 'package:open_file/open_file.dart';
import 'package:store_go_app/core/model/order_detail_model.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/view/screen/order_screen/invoice.dart';
import 'package:store_go_app/view/widget/common_appbar_widget.dart';
import 'package:store_go_app/view/widget/common_snak_bar_widget.dart';

import '../../new_widgets/shimmer.dart';

class InvoicePdfViewScreen extends StatefulWidget {
  final List<Product> productList;
  final OrderDetailData orderDetailData;
  final String tax;
  final double deliveryCharge;
  final double couponAmount;

  const InvoicePdfViewScreen({
    Key? key,
    required this.productList,
    required this.orderDetailData,
    required this.tax,
    required this.deliveryCharge,
    required this.couponAmount
  }) : super(key: key);

  @override
  InvoicePdfViewScreenState createState() => InvoicePdfViewScreenState();
}

class InvoicePdfViewScreenState extends State<InvoicePdfViewScreen> {
  PrintingInfo? printingInfo;
  final _data = const CustomData();

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final info = await Printing.info();
    if (mounted) {
      setState(() {
        printingInfo = info;
      });
    }
  }

  Future<void> _saveAsFile(
      BuildContext context,
      LayoutCallback build,
      PdfPageFormat pageFormat,
      ) async {
    final bytes = await build(pageFormat);

    final directory = Directory('/storage/emulated/0/Download');
    if (!directory.existsSync()) {
      directory.createSync();
    }

    final file = File('${directory.path}/Invoice_${widget.orderDetailData.orderId}.pdf');
    await file.writeAsBytes(bytes);

    if (mounted) {
      commonToast(type: AppSnackBarType.success, "document_saved".tr);
      await OpenFile.open(file.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? DarkThemeColor.cBackGround : AppColor.cLight;

    final actions = <PdfPreviewAction>[
      if (!kIsWeb)
        // THE ONE ACTION THIS SCREEN ADDS to the vendored preview, and it is an icon with
        // nothing else on it. `PdfPreviewAction` takes a `Widget`, so the name goes on the
        // `Icon` -- which is also the mechanism Android actually reads, per the note in
        // `common_appbar_widget.dart`: the engine composes its content description from
        // value+label+hint and never from a tooltip.
        PdfPreviewAction(
          icon: Icon(Icons.download, size: 20.sp, semanticLabel: 'download'.tr),
          onPressed: _saveAsFile,
        )
    ];

    return Scaffold(
      backgroundColor: bgColor,
      appBar: simpleAppBar(title: 'invoice'.tr,isBack: true ,isBold: true,label: null, onNewLabelTap: () {  }),
      body: Padding(
        padding: EdgeInsets.only(top: 10.h),
        child: PdfPreview(
          // A4, EXPLICITLY. Given no initialPageFormat, `PdfPreview` falls back to the printing
          // package's own default, and the Arabic capture showed the format control reading
          // "Letter" -- the US paper size -- to a Syrian merchant. The screen already assumed A4
          // twelve lines below, where loadingWidget is built at `aspectRatio: 1 / 1.414 // A4`,
          // so the placeholder and the document disagreed about the page they were drawing.
          // An invoice that prints at Letter is cropped or wrongly margined on every A4 sheet.
          // Pinned by test/screens/invoice_viewer_capture_test.dart.
          initialPageFormat: PdfPageFormat.a4,
          maxPageWidth: 700,
          pdfPreviewPageDecoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [BoxShadow(blurRadius: 10, color: Colors.black12)],
          ),
          scrollViewDecoration: BoxDecoration(color: bgColor),
          actions: actions,
          canChangeOrientation: false,
          canDebug: false,
          loadingWidget: AppShimmer(
            child: Padding(
              padding: EdgeInsets.all(16.w),
              child: AspectRatio(
                aspectRatio: 1 / 1.414, // A4
                child: ShimmerBox(width: double.infinity, radius: 4.r),
              ),
            ),
          ),
          onPrinted: _showPrintedToast,
          onShared: _showSharedToast,
          build: (PdfPageFormat format) {
            return generateInvoice(
              format,
              _data,
              widget.productList,
              widget.orderDetailData,
              widget.tax,
              widget.deliveryCharge,
              widget.couponAmount,
              widget.orderDetailData.currencySymbol ?? "",
            );
          },
        ),
      ),
    );
  }

  _showSharedToast(BuildContext context) {
    commonToast(type: AppSnackBarType.success, "document_shared_success".tr);
  }

  _showPrintedToast(BuildContext context) {
    commonToast(type: AppSnackBarType.success, 'document_printed_success'.tr);
  }
}