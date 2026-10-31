import { promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { cameraPicker, camera } from '@kit.CameraKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { orders, orderDetail, startOrder, submitRepair, manualReview, me, imageUrl, isLoggedIn, Session } from '../common/ApiClient';
import { WorkOrder, WorkOrderLog, orderStatusLabel, orderStatusColor, actionLabel, classLabel, issueTypeLabel } from '../model/Types';

@Component
export struct OrderView {
  @Prop @Watch('onTick') tick: number = 0;
  @State list: WorkOrder[] = [];
  @State loading: boolean = false;
  @State role: string = '';
  @State filter: string = 'all';
  @State openId: string = '';
  @State logs: WorkOrderLog[] = [];
  @State startingId: string = '';

  // 维修提交面板
  @State repairId: string = '';
  @State repairUri: string = '';
  @State repairRemark: string = '';
  @State submitting: boolean = false;

  // 人工复检面板
  @State reviewId: string = '';
  @State reviewRemark: string = '';

  private filters: string[] = ['all', 'assigned', 'processing', 'ai_passed', 'ai_rejected', 'closed'];

  aboutToAppear(): void {
    this.loadRole();
    this.load();
  }

  onTick(): void {
    this.load();
  }

  async loadRole(): Promise<void> {
    if (Session.user !== null && Session.user !== undefined) {
      this.role = Session.user.role;
      return;
    }
    try {
      const u = await me();
      this.role = u.role;
    } catch (e) {
      const err = e as BusinessError;
      console.error('loadRole failed: ' + err.message);
    }
  }

  async load(): Promise<void> {
    if (!isLoggedIn()) {
      return;
    }
    this.loading = true;
    try {
      const page = await orders(this.filter);
      this.list = page.records;
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2500 });
    }
    this.loading = false;
  }

  async toggle(id: string): Promise<void> {
    if (this.openId === id) {
      this.openId = '';
      this.logs = [];
      return;
    }
    this.openId = id;
    this.logs = [];
    try {
      const data = await orderDetail(id);
      this.logs = data.logs;
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2500 });
    }
  }

  // ---------- 维修提交 ----------
  async pickPhoto(): Promise<void> {
    try {
      const picker = new photoAccessHelper.PhotoViewPicker();
      const opts: photoAccessHelper.PhotoSelectOptions = {
        MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE,
        maxSelectNumber: 1
      };
      const res = await picker.select(opts);
      if (res.photoUris.length > 0) {
        this.repairUri = res.photoUris[0];
      }
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: '选择图片失败：' + err.message, duration: 2500 });
    }
  }

  async takePhoto(): Promise<void> {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      const profile: cameraPicker.PickerProfile = {
        cameraPosition: camera.CameraPosition.CAMERA_POSITION_BACK
      };
      const res = await cameraPicker.pick(ctx, [cameraPicker.PickerMediaType.PHOTO], profile);
      if (res.resultCode === 0 && res.resultUri.length > 0) {
        this.repairUri = res.resultUri;
      }
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: '拍照失败：' + err.message, duration: 2500 });
    }
  }

  async doStart(o: WorkOrder): Promise<void> {
    if (this.startingId.length > 0) return;
    this.startingId = o.id;
    try {
      const updated: WorkOrder = await startOrder(o.id);
      promptAction.showToast({ message: '已接单，开始维修', duration: 2000 });
      // 立即更新当前卡片，避免用户再次点击「接单维修」。
      o.status = updated.status;
      o.assigneeId = updated.assigneeId;
      o.deadline = updated.deadline;
      this.list = this.list.slice();
      this.openId = '';
      this.logs = [];
      this.reviewId = '';
      this.repairId = o.id;
      this.repairUri = '';
      this.repairRemark = '';
      // 若当前处于「待接单」筛选，自动切到「维修中」，工单不会从视野消失。
      if (this.filter === 'assigned') {
        this.filter = 'processing';
      }
      await this.load();
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2500 });
    } finally {
      this.startingId = '';
    }
  }

  async doSubmit(): Promise<void> {
    if (this.repairUri.length === 0) {
      promptAction.showToast({ message: '请先拍摄或选择维修后的现场照片', duration: 2500 });
      return;
    }
    if (this.repairRemark.length === 0) {
      promptAction.showToast({ message: '请填写维修说明', duration: 2500 });
      return;
    }
    this.submitting = true;
    try {
      const r: WorkOrder = await submitRepair(this.repairId, this.repairUri, this.repairRemark);
      this.repairId = '';
      this.repairUri = '';
      this.repairRemark = '';
      const ok: boolean = r.aiStatus === 'pass';
      promptAction.showToast({
        message: ok ? '提交成功，模型审核通过，等待管理员复检' : '提交成功，模型审核未通过，请返工',
        duration: 3000
      });
      this.load();
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 3000 });
    }
    this.submitting = false;
  }

  // ---------- 人工复检 ----------
  async doReview(pass: boolean): Promise<void> {
    this.submitting = true;
    try {
      await manualReview(this.reviewId, pass,
        pass ? (this.reviewRemark.length > 0 ? this.reviewRemark : '现场已修复，复检通过') : this.reviewRemark);
      this.reviewId = '';
      this.reviewRemark = '';
      promptAction.showToast({ message: pass ? '复检通过，工单已终止' : '已驳回，退回维修', duration: 2500 });
      this.load();
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 3000 });
    }
    this.submitting = false;
  }

  private timeText(t: string): string {
    if (t === null || t === undefined) {
      return '';
    }
    return t.replace('T', ' ').substring(0, 16);
  }

  private safe(v: string | undefined): string {
    if (v === null || v === undefined) {
      return '';
    }
    return v;
  }

  private canOperate(o: WorkOrder): boolean {
    if (this.role === 'admin') {
      return true;
    }
    return o.assigneeId !== undefined && o.assigneeId === this.myId();
  }

  private myId(): string {
    if (Session.user !== null && Session.user !== undefined) {
      return Session.user.id;
    }
    return '';
  }

  private filterText(f: string): string {
    if (f === 'all') return '全部';
    if (f === 'assigned') return '待接单';
    if (f === 'processing') return '维修中';
    if (f === 'ai_passed') return '待复检';
    if (f === 'ai_rejected') return '需返工';
    if (f === 'closed') return '已终止';
    return f;
  }

  build() {
    Column() {
      Row() {
        Text('处置工单')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#142B41')
        Text('共 ' + this.list.length.toString() + ' 条')
          .fontSize(10)
          .fontColor('#8498AA')
          .backgroundColor('#EAF2F8')
          .padding({ left: 7, right: 7, top: 3, bottom: 3 })
          .borderRadius(9)
          .margin({ left: 8 })
        Blank()
        Text('刷新')
          .fontSize(11)
          .fontColor('#0D8FB8')
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .backgroundColor('#E8F7FB')
          .borderRadius(12)
          .onClick(() => { this.load(); })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 14, bottom: 10 })

      Scroll() {
        Row({ space: 7 }) {
          ForEach(this.filters, (f: string) => {
            Text(this.filterText(f))
              .fontSize(11)
              .fontWeight(this.filter === f ? FontWeight.Medium : FontWeight.Normal)
              .fontColor(this.filter === f ? Color.White : '#60768A')
              .backgroundColor(this.filter === f ? '#0C90BE' : '#EEF4F9')
              .padding({ left: 11, right: 11, top: 6, bottom: 6 })
              .borderRadius(13)
              .onClick(() => { this.filter = f; this.load(); })
          }, (f: string) => f)
        }
        .padding({ right: 16 })
      }
      .width('100%')
      .padding({ left: 16, bottom: 10 })
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)

      if (this.list.length === 0 && !this.loading) {
        Column() {
          Text('暂无处置工单')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor('#61778A')
          Text('管理员评估问题并派单后，工单会出现在这里')
            .fontSize(10)
            .fontColor('#9AAAB8')
            .margin({ top: 6 })
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .padding({ top: 50, left: 30, right: 30 })
      }

      List({ space: 10 }) {
        ForEach(this.list, (o: WorkOrder) => {
          ListItem() {
            Column() {
              Row() {
                Text('工单 #' + o.id.toString())
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#1C344A')
                Text(orderStatusLabel(o.status))
                  .fontSize(9)
                  .fontColor(Color.White)
                  .backgroundColor(orderStatusColor(o.status))
                  .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                  .borderRadius(7)
                  .margin({ left: 8 })
                Blank()
                Text(issueTypeLabel(this.safe(o.issueType)) + ' · ' + classLabel(this.safe(o.className)))
                  .fontSize(9)
                  .fontColor('#1883A8')
                  .backgroundColor('#E7F7FB')
                  .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                  .borderRadius(6)
              }
              .width('100%')

              Text(this.safe(o.issueTitle).length > 0 ? this.safe(o.issueTitle) : ('问题 #' + o.issueId.toString()))
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor('#29435A')
                .margin({ top: 8 })
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')

              // 病害证据图（AI 巡检时的原始现场照片，处置员据此判断怎么修）
              if (this.safe(o.issueImageUrl).length > 0) {
                Image(imageUrl(this.safe(o.issueImageUrl)))
                  .width('100%')
                  .height(150)
                  .objectFit(ImageFit.Contain)
                  .borderRadius(11)
                  .backgroundColor('#F3F8FC')
                  .margin({ top: 8 })
                  .onClick(() => {
                    router.pushUrl({
                      url: 'pages/ImageViewer',
                      params: {
                        imagePath: this.safe(o.issueImageUrl),
                        title: '问题双检证据',
                        orderId: o.id
                      }
                    });
                  })
              }

              Row() {
                Text(this.safe(o.issueLocation))
                  .fontSize(11)
                  .fontColor('#7A8798')
                  .layoutWeight(1)
                  .maxLines(1)
                Text(this.timeText(o.createTime))
                  .fontSize(11)
                  .fontColor('#9AA6B4')
              }
              .width('100%')
              .margin({ top: 4 })

              if (o.aiStatus === 'pass' || o.aiStatus === 'reject') {
                Row() {
                  Text(o.aiStatus === 'pass' ? '✓ 模型审核通过' : '✕ 模型审核未通过')
                    .fontSize(12)
                    .fontColor(o.aiStatus === 'pass' ? '#00897B' : '#C62828')
                    .fontWeight(FontWeight.Medium)
                  Blank()
                  Text(((o.aiConfidence === undefined ? 0 : o.aiConfidence) * 100).toFixed(0) + '%')
                    .fontSize(11)
                    .fontColor('#7A8798')
                }
                .width('100%')
                .margin({ top: 8 })
                .padding(8)
                .backgroundColor(o.aiStatus === 'pass' ? '#E8F5F0' : '#FDECEA')
                .borderRadius(8)
              }

              if (o.manualStatus === 'pass' || o.manualStatus === 'reject') {
                Row() {
                  Text(o.manualStatus === 'pass' ? '✓ 管理员复检通过 · 工单已终止' : '✕ 管理员复检驳回')
                    .fontSize(12)
                    .fontColor(o.manualStatus === 'pass' ? '#2E7D32' : '#C62828')
                }
                .width('100%')
                .margin({ top: 6 })
                .padding(8)
                .backgroundColor(o.manualStatus === 'pass' ? '#E8F5E9' : '#FDECEA')
                .borderRadius(8)
              }

              // ---- 操作区 ----
              Row() {
                if (o.status === 'assigned' && this.role !== 'admin') {
                  Button(this.startingId === o.id ? '接单中…' : '接单维修')
                    .height(34)
                    .fontSize(13)
                    .backgroundColor(this.startingId === o.id ? '#93B7C7' : '#1565C0')
                    .borderRadius(8)
                    .enabled(this.startingId.length === 0)
                    .onClick(() => { this.doStart(o); })
                }
                if (this.role !== 'admin' && (o.status === 'processing' || o.status === 'ai_rejected') && this.canOperate(o)) {
                  Button(this.repairId === o.id ? '取消上传' : '提交维修结果')
                    .height(34)
                    .fontSize(13)
                    .backgroundColor(this.repairId === o.id ? '#EEF3FB' : '#EF6C00')
                    .fontColor(this.repairId === o.id ? '#1565C0' : Color.White)
                    .borderRadius(8)
                    .onClick(() => {
                      if (this.repairId === o.id) {
                        this.repairId = '';
                      } else {
                        this.repairId = o.id;
                        this.reviewId = '';
                        this.repairUri = '';
                        this.repairRemark = '';
                      }
                    })
                }
                if (o.status === 'ai_passed' && this.role === 'admin') {
                  Button(this.reviewId === o.id ? '取消复检' : '人工复检')
                    .height(34)
                    .fontSize(13)
                    .backgroundColor(this.reviewId === o.id ? '#EEF3FB' : '#2E7D32')
                    .fontColor(this.reviewId === o.id ? '#1565C0' : Color.White)
                    .borderRadius(8)
                    .onClick(() => {
                      if (this.reviewId === o.id) {
                        this.reviewId = '';
                      } else {
                        this.reviewId = o.id;
                        this.repairId = '';
                        this.reviewRemark = '';
                      }
                    })
                }
                Blank()
                Text(this.openId === o.id ? '收起' : '流转记录')
                  .fontSize(12)
                  .fontColor('#1565C0')
                  .onClick(() => { this.toggle(o.id); })
              }
              .width('100%')
              .margin({ top: 10 })

              // ---- 维修提交面板 ----
              if (this.repairId === o.id) {
                Column() {
                  if (this.repairUri.length > 0) {
                    Image(this.repairUri)
                      .width('100%')
                      .height(150)
                      .objectFit(ImageFit.Contain)
                      .borderRadius(10)
                  } else {
                    Column() {
                      Text('＋')
                        .fontSize(28)
                        .fontColor('#B4C0CE')
                      Text('拍摄或选择维修后的现场照片')
                        .fontSize(12)
                        .fontColor('#93A1B0')
                        .margin({ top: 6 })
                    }
                    .width('100%')
                    .height(120)
                    .justifyContent(FlexAlign.Center)
                    .backgroundColor('#F7F9FC')
                    .borderRadius(10)
                  }

                  Row() {
                    Button('拍照')
                      .layoutWeight(1)
                      .height(36)
                      .fontSize(13)
                      .backgroundColor('#EEF3FB')
                      .fontColor('#1565C0')
                      .borderRadius(8)
                      .onClick(() => { this.takePhoto(); })
                    Button('相册')
                      .layoutWeight(1)
                      .height(36)
                      .fontSize(13)
                      .margin({ left: 10 })
                      .backgroundColor('#EEF3FB')
                      .fontColor('#1565C0')
                      .borderRadius(8)
                      .onClick(() => { this.pickPhoto(); })
                  }
                  .width('100%')
                  .margin({ top: 10 })

                  TextArea({ placeholder: '维修说明：如 已铣刨重铺 3㎡ 沥青，裂缝已封闭' })
                    .width('100%')
                    .height(72)
                    .fontSize(13)
                    .backgroundColor('#F7F9FC')
                    .borderRadius(8)
                    .margin({ top: 10 })
                    .onChange((value: string) => { this.repairRemark = value; })

                  Button(this.submitting ? '提交中…' : '提交并交给模型审核')
                    .width('100%')
                    .height(42)
                    .fontSize(14)
                    .backgroundColor('#1565C0')
                    .borderRadius(10)
                    .margin({ top: 10 })
                    .enabled(!this.submitting)
                    .onClick(() => { this.doSubmit(); })
                }
                .width('100%')
                .margin({ top: 10 })
                .padding(12)
                .backgroundColor('#F7F9FC')
                .borderRadius(10)
              }

              // ---- 人工复检面板 ----
              if (this.reviewId === o.id) {
                Column() {
                  if (o.repairImageUrl !== undefined && this.safe(o.repairImageUrl).length > 0) {
                    Image(imageUrl(this.safe(o.repairImageUrl)))
                      .width('100%')
                      .height(150)
                      .objectFit(ImageFit.Contain)
                      .borderRadius(10)
                      .onClick(() => {
                        router.pushUrl({
                          url: 'pages/ImageViewer',
                          params: {
                            imagePath: this.safe(o.repairImageUrl),
                            title: '维修后 AI 复核',
                            orderId: o.id
                          }
                        });
                      })
                  }
                  Text('模型审核：' + this.safe(o.aiBasis))
                    .fontSize(12)
                    .fontColor('#00897B')
                    .width('100%')
                    .margin({ top: 8 })

                  TextArea({ placeholder: '复检意见：如 现场已修复，无残留病害' })
                    .width('100%')
                    .height(64)
                    .fontSize(13)
                    .backgroundColor(Color.White)
                    .borderRadius(8)
                    .margin({ top: 10 })
                    .onChange((value: string) => { this.reviewRemark = value; })

                  Row() {
                    Button('驳回返工')
                      .layoutWeight(1)
                      .height(40)
                      .fontSize(13)
                      .backgroundColor('#FDECEA')
                      .fontColor('#C62828')
                      .borderRadius(10)
                      .onClick(() => { this.doReview(false); })
                    Button('通过并终止')
                      .layoutWeight(1)
                      .height(40)
                      .fontSize(13)
                      .margin({ left: 10 })
                      .backgroundColor('#2E7D32')
                      .borderRadius(10)
                      .onClick(() => { this.doReview(true); })
                  }
                  .width('100%')
                  .margin({ top: 10 })
                }
                .width('100%')
                .margin({ top: 10 })
                .padding(12)
                .backgroundColor('#F1F8F4')
                .borderRadius(10)
              }

              // ---- 流转记录 ----
              if (this.openId === o.id) {
                Column() {
                  ForEach(this.logs, (l: WorkOrderLog) => {
                    Row() {
                      Text(this.timeText(l.createTime).substring(11))
                        .fontSize(11)
                        .fontColor('#9AA6B4')
                        .width(44)
                      Column() {
                        Text(actionLabel(l.action) + '：' + orderStatusLabel(this.safe(l.fromStatus)) +
                          ' → ' + orderStatusLabel(l.toStatus))
                          .fontSize(12)
                          .fontColor('#4A5866')
                        if (l.remark !== null && l.remark !== undefined && l.remark.length > 0) {
                          Text(l.remark)
                            .fontSize(11)
                            .fontColor('#8A97A6')
                            .margin({ top: 2 })
                        }
                      }
                      .layoutWeight(1)
                      .alignItems(HorizontalAlign.Start)
                    }
                    .width('100%')
                    .padding({ top: 6, bottom: 6 })
                  }, (l: WorkOrderLog) => l.id.toString())
                }
                .width('100%')
                .padding({ top: 4 })
              }
            }
            .width('100%')
            .padding(13)
            .backgroundColor(Color.White)
            .borderRadius(16)
            .border({ width: 1, color: '#E7EFF6' })
            .shadow({ radius: 16, color: '#0F173A56', offsetY: 5 })
          }
        }, (o: WorkOrder) => o.id.toString() + '_' + o.status)
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 16, right: 16, bottom: 12 })
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F1F5FA')
  }
}
