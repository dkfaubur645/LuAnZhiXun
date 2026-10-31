import { router, promptAction } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { imageUrl, detectDetail, issueDetail, orderDetail } from '../common/ApiClient';
import {
  DetectionDetail, DetectionRecord, RoadIssue, RiskAssessment, WorkOrder,
  classLabel, riskColor
} from '../model/Types';

interface ImageViewerParams {
  imagePath: string;
  title?: string;
  recordId?: string;
  issueId?: string;
  orderId?: string;
}

@Entry
@Component
struct ImageViewer {
  @State uri: string = '';
  @State title: string = '现场证据';
  @State scaleValue: number = 1;
  @State recordId: string = '';
  @State issueId: string = '';
  @State orderId: string = '';
  @State record: DetectionRecord | null = null;
  @State issue: RoadIssue | null = null;
  @State assessment: RiskAssessment | null = null;
  @State order: WorkOrder | null = null;
  @State details: DetectionDetail[] = [];
  @State imgW: number = 1200;
  @State imgH: number = 900;
  @State loading: boolean = false;
  private pollTimer: number = -1;
  private pollCount: number = 0;

  aboutToAppear(): void {
    const params = router.getParams() as ImageViewerParams;
    if (params !== null && params !== undefined) {
      this.uri = imageUrl(params.imagePath);
      if (params.title !== undefined && params.title !== null && params.title.length > 0) this.title = params.title;
      if (params.recordId !== undefined) this.recordId = params.recordId;
      if (params.issueId !== undefined) this.issueId = params.issueId;
      if (params.orderId !== undefined) this.orderId = params.orderId;
    }
    this.loadData();
  }

  aboutToDisappear(): void {
    this.stopPolling();
  }

  async loadData(): Promise<void> {
    this.loading = true;
    try {
      if (this.issueId.length > 0) {
        const data = await issueDetail(this.issueId);
        this.issue = data.issue;
        this.assessment = data.assessment;
        if (data.record !== undefined && data.record !== null) {
          this.applyRecord(data.record, data.details !== undefined ? data.details : []);
        } else if (data.issue.recordId !== undefined && data.issue.recordId !== null &&
          data.issue.recordId.length > 0) {
          const detection = await detectDetail(data.issue.recordId);
          this.applyRecord(detection.record, detection.details);
        }
      } else if (this.orderId.length > 0) {
        const data = await orderDetail(this.orderId);
        this.order = data.order;
        const issueData = await issueDetail(data.order.issueId);
        this.issue = issueData.issue;
        this.assessment = issueData.assessment;
        if (issueData.issue.recordId !== undefined && issueData.issue.recordId !== null &&
          issueData.issue.recordId.length > 0) {
          const detection = await detectDetail(issueData.issue.recordId);
          this.applyRecord(detection.record, detection.details);
        }
      } else if (this.recordId.length > 0) {
        const data = await detectDetail(this.recordId);
        this.applyRecord(data.record, data.details);
      }
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2200 });
    }
    this.loading = false;
    if (!this.pendingAi()) this.stopPolling();
    this.startPollingIfNeeded();
  }

  private applyRecord(rec: DetectionRecord | null,
    details: DetectionDetail[] | null | undefined): void {
    if (rec !== null) this.record = rec;
    this.details = details !== null && details !== undefined ? details : [];
    if (this.details.length > 0 && this.details[0].imageWidth > 0 && this.details[0].imageHeight > 0) {
      this.imgW = this.details[0].imageWidth;
      this.imgH = this.details[0].imageHeight;
    }
  }

  private aiVerdict(): string {
    if (this.issue !== null && this.issue.aiVerdict !== undefined && this.issue.aiVerdict !== null) {
      return this.issue.aiVerdict;
    }
    if (this.record !== null && this.record.aiVerdict !== undefined && this.record.aiVerdict !== null) {
      return this.record.aiVerdict;
    }
    return '';
  }

  private aiRisk(): string {
    if (this.issue !== null && this.issue.aiRiskLevel !== undefined && this.issue.aiRiskLevel !== null) {
      return this.issue.aiRiskLevel;
    }
    if (this.record !== null && this.record.aiRiskLevel !== undefined && this.record.aiRiskLevel !== null) {
      return this.record.aiRiskLevel;
    }
    return '';
  }

  private aiReason(): string {
    if (this.issue !== null && this.issue.aiReason !== undefined && this.issue.aiReason !== null) {
      return this.issue.aiReason;
    }
    return this.record !== null && this.record.aiReason !== undefined && this.record.aiReason !== null
      ? this.record.aiReason : '';
  }

  private aiSuggestion(): string {
    if (this.issue !== null && this.issue.aiSuggestion !== undefined && this.issue.aiSuggestion !== null) {
      return this.issue.aiSuggestion;
    }
    return this.record !== null && this.record.aiSuggestion !== undefined && this.record.aiSuggestion !== null
      ? this.record.aiSuggestion : '';
  }

  private aiCitations(): string {
    if (this.issue !== null && this.issue.aiCitations !== undefined && this.issue.aiCitations !== null) {
      return this.issue.aiCitations;
    }
    return this.record !== null && this.record.aiCitations !== undefined && this.record.aiCitations !== null
      ? this.record.aiCitations : '';
  }

  private aiVisualDesc(): string {
    if (this.issue !== null && this.issue.aiVisualDesc !== undefined && this.issue.aiVisualDesc !== null) {
      return this.issue.aiVisualDesc;
    }
    return this.record !== null && this.record.aiVisualDesc !== undefined && this.record.aiVisualDesc !== null
      ? this.record.aiVisualDesc : '';
  }

  private aiModel(): string {
    if (this.issue !== null && this.issue.aiModel !== undefined && this.issue.aiModel !== null) {
      return this.issue.aiModel;
    }
    return this.record !== null && this.record.aiModel !== undefined && this.record.aiModel !== null
      ? this.record.aiModel : '';
  }

  private hasAi(): boolean {
    return this.aiVerdict().length > 0 ||
      (this.order !== null && this.order.aiStatus !== undefined && this.order.aiStatus !== null &&
        this.order.aiStatus.length > 0);
  }

  private aiSource(): string {
    if (this.record !== null && this.record.aiSource !== undefined && this.record.aiSource !== null) {
      return this.record.aiSource;
    }
    return '';
  }

  private aiSourceText(): string {
    const source = this.aiSource();
    if (source === 'fallback') return '语义降级';
    if (source === 'dashscope-vl') return '视觉读图';
    if (source.length > 0) return '真实调用';
    return this.pendingAi() ? '复核中' : '未调用';
  }

  private aiLatency(): string {
    if (this.record === null || this.record.aiLatencyMs === undefined || this.record.aiLatencyMs === null) return '';
    return '耗时 ' + this.record.aiLatencyMs.toString() + 'ms';
  }

  private ruleRisk(): string {
    if (this.assessment !== null && this.assessment.level !== undefined && this.assessment.level !== null &&
      this.assessment.level.length > 0) return this.assessment.level;
    return this.record !== null && this.record.riskLevel !== undefined && this.record.riskLevel !== null
      ? this.record.riskLevel : '';
  }

  private riskText(level: string): string {
    if (level === 'low') return '无风险';
    if (level === 'medium') return '中风险';
    if (level === 'high') return '高风险';
    if (level === 'critical') return '严重';
    return '未评估';
  }

  private topConfidence(): string {
    let top = 0;
    for (let i = 0; i < this.details.length; i++) {
      if (this.details[i].confidence > top) top = this.details[i].confidence;
    }
    return this.details.length > 0 ? (top * 100).toFixed(1) + '%' : '—';
  }

  private classSummary(): string {
    const labels: string[] = [];
    for (let i = 0; i < this.details.length; i++) {
      const label = classLabel(this.details[i].className);
      if (labels.indexOf(label) < 0) labels.push(label);
    }
    return labels.length > 0 ? labels.join(' · ') : '未检出目标';
  }

  private hasRiskDisagreement(): boolean {
    const rule = this.ruleRisk();
    const ai = this.aiRisk();
    return rule.length > 0 && ai.length > 0 && rule !== ai;
  }

  private pendingAi(): boolean {
    if (this.order !== null && this.order.aiStatus === 'pending') return true;
    return (this.record !== null || this.issue !== null) && !this.hasAi();
  }

  private startPollingIfNeeded(): void {
    if (!this.pendingAi() || this.pollCount >= 12) return;
    if (this.pollTimer !== -1) return;
    this.pollTimer = setInterval(() => {
      this.pollCount++;
      if (!this.pendingAi() || this.pollCount >= 12) {
        this.stopPolling();
        return;
      }
      this.loadData();
    }, 5000);
  }

  private stopPolling(): void {
    if (this.pollTimer !== -1) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  private verdictText(): string {
    const value = this.aiVerdict();
    if (value === 'confirm') return '确认属实';
    if (value === 'reject' && this.details.length === 0) return '确认无异常';
    if (value === 'reject') return '判定误报';
    if (value === 'uncertain') return '存疑待核';
    if (this.order !== null && this.order.aiStatus === 'pass') return '维修合格';
    if (this.order !== null && this.order.aiStatus === 'reject') return '仍有残留';
    return this.pendingAi() ? 'AI 复核中' : '未提供 AI 结论';
  }

  private verdictColor(): string {
    const value = this.aiVerdict();
    if (value === 'confirm') return '#18B67C';
    if (value === 'reject' && this.details.length === 0) return '#18B67C';
    if (value === 'reject') return '#73879A';
    if (value === 'uncertain') return '#E9A52F';
    if (this.order !== null && this.order.aiStatus === 'pass') return '#18B67C';
    if (this.order !== null && this.order.aiStatus === 'reject') return '#D94A5A';
    return '#8094A7';
  }

  private pct(value: number, total: number): string {
    return total > 0 ? (value / total * 100).toFixed(2) + '%' : '0%';
  }

  @Builder
  targetRow(detail: DetectionDetail, index: number) {
    Row() {
      Text((index + 1).toString().padStart(2, '0'))
        .fontSize(9)
        .fontWeight(FontWeight.Bold)
        .fontColor('#13A2C0')
      Text(classLabel(detail.className))
        .fontSize(10)
        .fontWeight(FontWeight.Medium)
        .fontColor('#273F55')
        .layoutWeight(1)
        .margin({ left: 7 })
      Text((detail.confidence * 100).toFixed(1) + '%')
        .fontSize(10)
        .fontWeight(FontWeight.Medium)
        .fontColor(detail.confidence >= 0.7 ? '#198B67' : '#D77A13')
      Text('x' + detail.boxX1.toString() + ' y' + detail.boxY1.toString())
        .fontSize(8)
        .fontColor('#8FA0AF')
        .margin({ left: 8 })
    }
    .width('100%')
    .padding({ top: 9, bottom: 9 })
    .border({ width: { bottom: 0.5 }, color: '#EDF2F6' })
  }

  build() {
    Column() {
      Row() {
        Text('‹')
          .fontSize(28)
          .fontColor('#F4FBFF')
          .width(40)
          .height(40)
          .textAlign(TextAlign.Center)
          .backgroundColor('#18FFFFFF')
          .borderRadius(11)
          .onClick(() => { router.back(); })
        Column({ space: 2 }) {
          Text(this.title)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor('#EAF7FF')
          Text('视觉证据 · ' + this.details.length.toString() + ' 处目标')
            .fontSize(9)
            .fontColor('#7391A8')
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: 11 })
        Row({ space: 5 }) {
          Row().width(5).height(5).borderRadius(3).backgroundColor(this.verdictColor())
          Text(this.hasAi() ? 'AI 已研判' : (this.pendingAi() ? 'AI 研判中' : '无 AI 结论'))
            .fontSize(9)
            .fontColor('#9CB2C4')
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 10 })
      .backgroundColor('#081728')

      Scroll() {
        Column({ space: 12 }) {
          Column() {
            Stack({ alignContent: Alignment.TopStart }) {
              Image(this.uri)
                .width('100%')
                .height('100%')
                .objectFit(ImageFit.Fill)
                .scale({ x: this.scaleValue, y: this.scaleValue })

              if (this.details.length > 0) {
                ForEach(this.details, (detail: DetectionDetail) => {
                  Column() {
                    Text(classLabel(detail.className))
                      .fontSize(8)
                      .fontColor(Color.White)
                      .backgroundColor('#D70B8EAF')
                      .padding({ left: 4, right: 4, top: 1, bottom: 1 })
                      .borderRadius(3)
                  }
                  .position({
                    x: this.pct(detail.boxX1, this.imgW),
                    y: this.pct(detail.boxY1, this.imgH)
                  })
                  .width(this.pct(detail.boxX2 - detail.boxX1, this.imgW))
                  .height(this.pct(detail.boxY2 - detail.boxY1, this.imgH))
                  .border({ width: 1.5, color: '#27D6E8' })
                  .borderRadius(3)
                }, (detail: DetectionDetail, index: number) =>
                  detail.id.toString() + '_' + index.toString())
              }
            }
            .width('100%')
            .aspectRatio(this.imgW / this.imgH)
            .clip(true)
            .gesture(
              PinchGesture({ fingers: 2 })
                .onActionUpdate((event: GestureEvent) => {
                  this.scaleValue = Math.min(3, Math.max(1, event.scale));
                })
            )
          }
          .width('100%')
          .padding(10)
          .backgroundColor('#050B14')

          Column() {
            Row() {
              Text('YOLO 视觉识别')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor('#1B344A')
              Blank()
              Text(this.details.length.toString() + ' 处')
                .fontSize(9)
                .fontColor('#0B8FB4')
                .backgroundColor('#E5F7FB')
                .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                .borderRadius(7)
            }
            .width('100%')
            if (this.details.length > 0) {
              ForEach(this.details, (detail: DetectionDetail, index: number) => {
                this.targetRow(detail, index)
              }, (detail: DetectionDetail, index: number) => detail.id.toString() + '_' + index.toString())
            } else {
              Text('本帧未检出目标')
                .fontSize(11)
                .fontColor('#899CAD')
                .width('100%')
                .padding({ top: 12, bottom: 8 })
            }
          }
          .width('100%')
          .padding(14)
          .backgroundColor(Color.White)
          .borderRadius(16)
          .border({ width: 1, color: '#E7EFF6' })

          Column({ space: 9 }) {
            Row() {
              Row({ space: 6 }) {
                Row().width(7).height(7).borderRadius(4).backgroundColor(this.verdictColor())
                Text('AI 双检研判')
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#F2FAFF')
              }
              Blank()
              Text(this.aiSourceText())
                .fontSize(8)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.aiSource() === 'fallback' ? '#FFC46B' : '#78D8EA')
                .backgroundColor(this.aiSource() === 'fallback' ? '#26F4A62A' : '#1A37D6E8')
                .padding({ left: 7, right: 7, top: 3, bottom: 3 })
                .borderRadius(8)
            }
            .width('100%')

            Row() {
              Column({ space: 5 }) {
                Row({ space: 5 }) {
                  Text('01')
                    .fontSize(8)
                    .fontWeight(FontWeight.Bold)
                    .fontColor('#061A2B')
                    .backgroundColor('#77DDEA')
                    .width(20)
                    .height(20)
                    .textAlign(TextAlign.Center)
                    .borderRadius(10)
                  Text('YOLO 视觉定位')
                    .fontSize(10)
                    .fontWeight(FontWeight.Medium)
                    .fontColor('#BBD5E4')
                }
                .width('100%')
                Text(this.details.length.toString())
                  .fontSize(28)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.details.length > 0 ? '#F2FAFF' : '#7F9AAB')
                Text('处目标 · 最高 ' + this.topConfidence())
                  .fontSize(9)
                  .fontColor('#82A4B8')
                Text(this.classSummary())
                  .fontSize(9)
                  .fontColor('#B4CCDA')
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
                Text('规则定级 · ' + this.riskText(this.ruleRisk()))
                  .fontSize(9)
                  .fontColor(riskColor(this.ruleRisk()))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              .padding(11)
              .backgroundColor('#12FFFFFF')
              .borderRadius(11)
              .border({ width: 1, color: '#1DFFFFFF' })

              Column({ space: 3 }) {
                Text('→')
                  .fontSize(17)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#58CEE5')
                Text('二次复核')
                  .fontSize(7)
                  .fontColor('#64869B')
              }
              .width(44)
              .alignItems(HorizontalAlign.Center)

              Column({ space: 5 }) {
                Row({ space: 5 }) {
                  Text('02')
                    .fontSize(8)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(Color.White)
                    .backgroundColor(this.verdictColor())
                    .width(20)
                    .height(20)
                    .textAlign(TextAlign.Center)
                    .borderRadius(10)
                  Text('视觉大模型')
                    .fontSize(10)
                    .fontWeight(FontWeight.Medium)
                    .fontColor('#D8E8F2')
                }
                .width('100%')
                Text(this.verdictText())
                  .fontSize(this.pendingAi() ? 16 : 20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.verdictColor())
                  .maxLines(2)
                Text(this.pendingAi() ? '后台读图复核中' : '复核结论')
                  .fontSize(9)
                  .fontColor('#82A4B8')
                Text('AI 定级 · ' + this.riskText(this.aiRisk()))
                  .fontSize(9)
                  .fontColor(riskColor(this.aiRisk()))
                Text(this.aiLatency().length > 0 ? this.aiLatency() :
                  (this.aiModel().length > 0 ? this.aiModel() : '等待模型返回'))
                  .fontSize(8)
                  .fontColor('#6F91A5')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              .padding(11)
              .backgroundColor('#100B1A29')
              .borderRadius(11)
              .border({ width: 1, color: '#3A78D8EA' })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            if (this.hasRiskDisagreement()) {
              Row({ space: 7 }) {
                Row()
                  .width(6)
                  .height(6)
                  .borderRadius(3)
                  .backgroundColor('#F2B84B')
                Text('双检分歧')
                  .fontSize(9)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#FFD27A')
                Text('规则 ' + this.riskText(this.ruleRisk()) + ' · AI ' + this.riskText(this.aiRisk()) +
                  '，建议人工重点复核')
                  .fontSize(9)
                  .fontColor('#E9C98E')
                  .layoutWeight(1)
              }
              .width('100%')
              .padding({ left: 9, right: 9, top: 7, bottom: 7 })
              .backgroundColor('#26F2B84B')
              .borderRadius(8)
            }

            Row() {
              Text('结论证据')
                .fontSize(9)
                .fontWeight(FontWeight.Medium)
                .fontColor('#8CB6C9')
              Blank()
              Text('YOLO → 视觉模型 → 风险规则')
                .fontSize(8)
                .fontColor('#64879B')
            }
            .width('100%')

            if (this.pendingAi()) {
              Text('后台复核通常需要 10–30 秒，结果返回后会自动更新')
                .fontSize(10)
                .fontColor('#91ADC0')
                .lineHeight(17)
                .width('100%')
            }
            if (this.aiVisualDesc().length > 0) {
              Column({ space: 3 }) {
                Text('大模型读图所见')
                  .fontSize(9)
                  .fontWeight(FontWeight.Medium)
                  .fontColor('#8BCDE0')
                Text(this.aiVisualDesc())
                  .fontSize(10)
                  .fontColor('#D7EAF4')
                  .lineHeight(17)
              }
              .width('100%')
              .padding(10)
              .backgroundColor('#11FFFFFF')
              .borderRadius(9)
            }
            if (this.aiReason().length > 0) {
              Column({ space: 3 }) {
                Text('研判依据')
                  .fontSize(9)
                  .fontColor('#86A5B9')
                Text(this.aiReason())
                  .fontSize(10)
                  .fontColor('#C4D8E5')
                  .lineHeight(17)
              }
              .width('100%')
            }
            if (this.aiSuggestion().length > 0) {
              Column({ space: 3 }) {
                Text('处置建议')
                  .fontSize(9)
                  .fontColor('#79D6B5')
                Text(this.aiSuggestion())
                  .fontSize(10)
                  .fontColor('#D6F4E8')
                  .lineHeight(17)
              }
              .width('100%')
            }
            if (this.aiCitations().length > 0) {
              Text('规范依据 · ' + this.aiCitations())
                .fontSize(9)
                .fontColor('#7792A6')
                .lineHeight(16)
                .width('100%')
            }

            if (this.order !== null && this.order.aiBasis !== undefined && this.order.aiBasis !== null &&
              this.order.aiBasis.length > 0) {
              Row() {
                Text('维修后模型审核')
                  .fontSize(9)
                  .fontColor('#8CA4B6')
                Text(this.order.aiBasis)
                  .fontSize(10)
                  .fontColor('#D4E7F2')
                  .layoutWeight(1)
                  .margin({ left: 8 })
              }
              .width('100%')
              .padding({ top: 8 })
              .border({ width: { top: 0.5 }, color: '#2AFFFFFF' })
            }
          }
          .width('100%')
          .padding(15)
          .borderRadius(17)
          .linearGradient({
            angle: 125,
            colors: [['#0A1C30', 0.0], ['#102D45', 0.68], ['#0D354C', 1.0]]
          })

          Text(this.loading ? '正在同步复核结果…' : '双指缩放图片查看检测框细节')
            .fontSize(9)
            .fontColor('#8B9FAF')
            .width('100%')
            .textAlign(TextAlign.Center)
            .margin({ bottom: 18 })
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 12, bottom: 16 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#EEF3F8')
  }
}
