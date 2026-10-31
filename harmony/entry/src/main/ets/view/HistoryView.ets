import { router, promptAction } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { detectPage, imageUrl, isLoggedIn } from '../common/ApiClient';
import { DetectionRecord, riskColor } from '../model/Types';

@Component
export struct HistoryView {
  @Prop @Watch('onTick') tick: number = 0;
  @Prop adminMode: boolean = false;
  @State records: DetectionRecord[] = [];
  @State total: number = 0;
  @State loading: boolean = false;
  @State filter: string = 'all';

  aboutToAppear(): void {
    this.load();
  }

  onTick(): void {
    this.load();
  }

  async load(): Promise<void> {
    if (!isLoggedIn() || this.loading) return;
    this.loading = true;
    try {
      const page = await detectPage(1, 50);
      this.records = page.records;
      this.total = page.total;
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2200 });
    }
    this.loading = false;
  }

  private timeText(value: string): string {
    if (value === null || value === undefined || value.length === 0) return '时间未知';
    return value.replace('T', ' ').substring(0, 16);
  }

  private modelText(rec: DetectionRecord): string {
    if (rec.modelName === null || rec.modelName === undefined || rec.modelName.length === 0) {
      return '-';
    }
    if (rec.modelName.indexOf('best_m512') >= 0 || rec.modelName.indexOf('damage') >= 0) {
      return '路安·病害识别模型 V1';
    }
    return rec.modelName;
  }

  private detectedText(rec: DetectionRecord): string {
    if (rec.detailCount !== undefined && rec.detailCount !== null && rec.detailCount > 0) {
      return '检出 ' + rec.detailCount.toString() + ' 处目标';
    }
    return '本帧未检出异常';
  }

  private riskText(level: string): string {
    if (level === 'low') return '无风险';
    if (level === 'medium') return '中风险';
    if (level === 'high') return '高风险';
    if (level === 'critical') return '严重';
    return '未评估';
  }

  private dataText(rec: DetectionRecord): string {
    return rec.simulated ? '模拟推流' : '真实采集';
  }

  private hasAiResult(rec: DetectionRecord): boolean {
    return rec.aiSource !== null && rec.aiSource !== undefined && rec.aiSource.length > 0;
  }

  private aiText(rec: DetectionRecord): string {
    if (!this.hasAiResult(rec)) return '大模型研判中';
    if (rec.aiVerdict === 'reject' &&
      (rec.detailCount === undefined || rec.detailCount === null || rec.detailCount === 0)) {
      return '确认无异常';
    }
    if (rec.aiVerdict === 'confirm') return '确认属实';
    if (rec.aiVerdict === 'reject') return '判定误报';
    if (rec.aiVerdict === 'uncertain') return '存疑待核';
    return '大模型研判中';
  }

  private aiColor(rec: DetectionRecord): string {
    if (rec.aiVerdict === 'reject' &&
      (rec.detailCount === undefined || rec.detailCount === null || rec.detailCount === 0)) {
      return '#168B66';
    }
    if (rec.aiVerdict === 'confirm') return '#168B66';
    if (rec.aiVerdict === 'uncertain') return '#B06D00';
    if (rec.aiVerdict === 'reject') return '#687B8C';
    return '#4F7891';
  }

  private matchesFilter(rec: DetectionRecord): boolean {
    if (this.filter === 'detected') {
      return rec.detailCount !== undefined && rec.detailCount !== null && rec.detailCount > 0;
    }
    if (this.filter === 'ai') {
      const yoloPositive: boolean =
        rec.detailCount !== undefined && rec.detailCount !== null && rec.detailCount > 0;
      return (yoloPositive && rec.aiVerdict === 'reject') || rec.aiVerdict === 'uncertain';
    }
    return true;
  }

  private filteredRecords(): DetectionRecord[] {
    const rows: DetectionRecord[] = [];
    for (let i = 0; i < this.records.length; i++) {
      if (this.matchesFilter(this.records[i])) rows.push(this.records[i]);
    }
    return rows;
  }

  async openEvidence(rec: DetectionRecord): Promise<void> {
    if (rec.imageUrl === null || rec.imageUrl === undefined || rec.imageUrl.length === 0) {
      promptAction.showToast({ message: '该记录没有可查看的现场图片', duration: 2200 });
      return;
    }
    try {
      await router.pushUrl({
        url: 'pages/ImageViewer',
        params: {
          imagePath: rec.imageUrl,
          title: '检测记录双检证据',
          recordId: rec.id
        }
      });
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: '打开图片失败：' + err.message, duration: 2200 });
    }
  }

  async reportRecord(rec: DetectionRecord): Promise<void> {
    try {
      await router.pushUrl({
        url: 'pages/ReportPage',
        params: {
          recordId: rec.id,
          imageUrl: rec.imageUrl,
          title: '道路异常待核实'
        }
      });
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: '打开发起页失败：' + err.message, duration: 2200 });
    }
  }

  @Builder
  filterButton(text: string, value: string) {
    Text(text)
      .fontSize(11)
      .fontWeight(this.filter === value ? FontWeight.Medium : FontWeight.Normal)
      .fontColor(this.filter === value ? Color.White : '#61768A')
      .backgroundColor(this.filter === value ? '#0C90BE' : '#EBF2F8')
      .padding({ left: 13, right: 13, top: 6, bottom: 6 })
      .borderRadius(14)
      .onClick(() => { this.filter = value; })
  }

  build() {
    Column() {
      Row() {
        Text(this.adminMode ? '检测记录' : '巡检历史')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#142B41')
        Text('共 ' + this.total.toString() + ' 条')
          .fontSize(10)
          .fontColor('#8498AA')
          .backgroundColor('#EAF2F8')
          .padding({ left: 7, right: 7, top: 3, bottom: 3 })
          .borderRadius(9)
          .margin({ left: 8 })
        Blank()
        Text(this.loading ? '同步中…' : '刷新')
          .fontSize(11)
          .fontColor('#0D8FB8')
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .backgroundColor('#E8F7FB')
          .borderRadius(12)
          .onClick(() => { this.load(); })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 16, bottom: 10 })

      Column({ space: 8 }) {
        Row() {
          Row({ space: 6 }) {
            Row().width(6).height(6).borderRadius(3).backgroundColor('#1CB7D1')
            Text('视觉证据流')
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor('#27445B')
          }
          Blank()
          Text('实时帧 · 识别框 · 双检留痕')
            .fontSize(9)
            .fontColor('#7E94A6')
        }
        .width('100%')

        Row({ space: 7 }) {
          this.filterButton('全部', 'all')
          this.filterButton('有检出', 'detected')
          this.filterButton('双检提示', 'ai')
        }
        .width('100%')
      }
      .width('100%')
      .padding(11)
      .margin({ left: 14, right: 14, bottom: 10 })
      .backgroundColor('#F8FBFE')
      .borderRadius(14)
      .border({ width: 1, color: '#E2EDF5' })

      if (this.filteredRecords().length === 0 && !this.loading) {
        Column({ space: 8 }) {
          Text('◎')
            .fontSize(27)
            .fontColor('#1CB7D1')
            .width(54)
            .height(54)
            .textAlign(TextAlign.Center)
            .backgroundColor('#E8F7FB')
            .borderRadius(17)
          Text(this.adminMode ? '暂无检测记录' : '暂无巡检记录')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor('#71869A')
          Text(this.filter === 'all' ? '新检测结果会实时出现在这里' : '当前筛选条件下没有记录')
            .fontSize(10)
            .fontColor('#96A7B6')
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10 }) {
          ForEach(this.filteredRecords(), (rec: DetectionRecord) => {
            ListItem() {
              Column({ space: 9 }) {
                Row() {
                  Column({ space: 3 }) {
                    Text(this.detectedText(rec))
                      .fontSize(13)
                      .fontWeight(FontWeight.Bold)
                      .fontColor('#17334B')
                    Text(this.timeText(rec.createTime))
                      .fontSize(9)
                      .fontColor('#8A9BAD')
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                  Row({ space: 6 }) {
                    Text(this.dataText(rec))
                      .fontSize(8)
                      .fontColor(rec.simulated ? '#B26A00' : '#168B66')
                      .backgroundColor(rec.simulated ? '#FFF4E0' : '#E9F8F2')
                      .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                      .borderRadius(6)
                    Text('YOLO ' + this.riskText(rec.riskLevel))
                      .fontSize(9)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(Color.White)
                      .backgroundColor(riskColor(rec.riskLevel))
                      .padding({ left: 7, right: 7, top: 3, bottom: 3 })
                      .borderRadius(8)
                  }
                }
                .width('100%')

                Row({ space: 11 }) {
                  if (rec.imageUrl !== null && rec.imageUrl !== undefined && rec.imageUrl.length > 0) {
                    Image(imageUrl(rec.imageUrl))
                      .width(88)
                      .height(76)
                      .borderRadius(12)
                      .objectFit(ImageFit.Cover)
                      .backgroundColor('#EDF1F6')
                      .border({ width: 1, color: '#E1EBF3' })
                      .onClick(() => { this.openEvidence(rec); })
                  } else {
                    Text('暂无图片')
                      .width(88)
                      .height(76)
                      .fontSize(9)
                      .fontColor('#9AAAB8')
                      .textAlign(TextAlign.Center)
                      .backgroundColor('#F1F4F7')
                      .borderRadius(12)
                  }

                  Column({ space: 6 }) {
                    Row({ space: 6 }) {
                      Text(this.aiText(rec))
                        .fontSize(9)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.aiColor(rec))
                        .backgroundColor('#F0F5F8')
                        .padding({ left: 7, right: 7, top: 3, bottom: 3 })
                        .borderRadius(7)
                      if (rec.aiSource === 'dashscope-vl') {
                        Text('已读图')
                          .fontSize(8)
                          .fontColor('#0D84A1')
                      }
                    }
                    .width('100%')

                    Text('模型 · ' + this.modelText(rec))
                      .fontSize(9)
                      .fontColor('#687D90')
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .width('100%')

                    Row({ space: 10 }) {
                      Text('YOLO ' + (rec.detailCount !== undefined && rec.detailCount !== null ?
                        rec.detailCount.toString() : '0') + ' 处')
                        .fontSize(9)
                        .fontColor('#7B8FA1')
                      if (rec.aiRiskLevel !== null && rec.aiRiskLevel !== undefined &&
                        rec.aiRiskLevel.length > 0) {
                        Text('AI 定级 ' + this.riskText(rec.aiRiskLevel))
                          .fontSize(9)
                          .fontColor('#7B8FA1')
                      }
                    }
                    .width('100%')
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                }
                .width('100%')

                Row({ space: 7 }) {
                  Button('查看图片与双检')
                    .layoutWeight(1)
                    .height(37)
                    .fontSize(10)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(Color.White)
                    .backgroundColor('#0B8FBE')
                    .borderRadius(10)
                    .onClick(() => { this.openEvidence(rec); })
                  if (!this.adminMode) {
                    Button('上报问题')
                      .height(37)
                      .fontSize(10)
                      .fontColor('#1565C0')
                      .backgroundColor('#EEF3FB')
                      .borderRadius(10)
                      .onClick(() => { this.reportRecord(rec); })
                  }
                }
                .width('100%')

                Text('记录 #' + rec.id + ' · ' + rec.requestId)
                  .fontSize(8)
                  .fontColor('#9BAAB7')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
              }
              .width('100%')
              .padding(13)
              .backgroundColor(Color.White)
              .borderRadius(16)
              .border({ width: 1, color: '#E7EFF6' })
              .shadow({ radius: 14, color: '#0C173A56', offsetY: 5 })
            }
          }, (rec: DetectionRecord) => rec.id.toString())
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 14, right: 14, bottom: 14 })
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F1F5FA')
  }
}
