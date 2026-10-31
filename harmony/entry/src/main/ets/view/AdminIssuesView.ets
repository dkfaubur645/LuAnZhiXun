import { promptAction, router } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import {
  myIssues, reviewIssue, assignIssue, repairers, imageUrl, isLoggedIn
} from '../common/ApiClient';
import {
  RoadIssue, UserInfo, riskLabel, riskColor, classLabel, issueStatusLabel
} from '../model/Types';

@Component
export struct AdminIssuesView {
  @Prop @Watch('onTick') tick: number = 0;
  @State issues: RoadIssue[] = [];
  @State total: number = 0;
  @State loading: boolean = false;
  @State filter: string = 'pending';
  @State repairerList: UserInfo[] = [];
  @State selectedAssignee: string = '';
  @State actionLoading: boolean = false;
  @State actionId: string = '';
  @State actionText: string = '';
  @State assignIssueId: string = '';
  @State assignIssueTitle: string = '';
  @State assignIssueRisk: string = '';
  @State assignIssueRiskLevel: string = '';
  @State assignIssueStatus: string = '';

  aboutToAppear(): void {
    this.load();
    this.loadRepairers();
  }
  onTick(): void { this.load(); }

  async load(): Promise<void> {
    if (!isLoggedIn()) return;
    this.loading = true;
    try {
      const page = await myIssues();
      const filtered: RoadIssue[] = [];
      for (let i = 0; i < page.records.length; i++) {
        const issue = page.records[i];
        if (this.filter === 'all'
          || (this.filter === 'pending' && (issue.status === 'open' || issue.status === 'assessed')
            && this.isEligibleForReview(issue))
          || (this.filter === 'repair' && issue.status === 'repair')) {
          filtered.push(issue);
        }
      }
      this.issues = filtered;
      this.total = filtered.length;
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2200 });
    }
    this.loading = false;
  }

  async loadRepairers(): Promise<void> {
    try {
      this.repairerList = await repairers();
    } catch (e) {
      console.error('load repairers failed');
    }
  }

  openEvidence(issue: RoadIssue): void {
    if (issue.imageUrl === undefined || issue.imageUrl.length === 0) {
      promptAction.showToast({ message: '该问题没有可查看的证据图', duration: 1800 });
      return;
    }
    router.pushUrl({
      url: 'pages/ImageViewer',
      params: {
        imagePath: issue.imageUrl,
        title: '风险审核证据',
        issueId: issue.id,
        recordId: issue.recordId
      }
    });
  }

  private assigneeName(): string {
    for (let i = 0; i < this.repairerList.length; i++) {
      if (this.repairerList[i].id === this.selectedAssignee) return this.repairerList[i].nickname;
    }
    return '';
  }

  private isBusy(issue: RoadIssue, action: string): boolean {
    return this.actionLoading && this.actionId === issue.id && this.actionText === action;
  }

  openAssignDialog(issue: RoadIssue): void {
    if (this.actionLoading) return;
    this.assignIssueId = issue.id;
    this.assignIssueTitle = issue.title;
    this.assignIssueRisk = this.risk(issue);
    this.assignIssueRiskLevel = issue.severity !== undefined ? issue.severity : '';
    this.assignIssueStatus = issue.status;
    this.selectedAssignee = '';
  }

  closeAssignDialog(): void {
    if (this.actionLoading) return;
    this.assignIssueId = '';
    this.assignIssueTitle = '';
    this.assignIssueRisk = '';
    this.assignIssueRiskLevel = '';
    this.assignIssueStatus = '';
  }

  async confirmApproveAndAssign(): Promise<void> {
    if (this.assignIssueId.length === 0) return;
    if (this.actionLoading) return;
    if (this.selectedAssignee.length === 0) {
      promptAction.showToast({ message: '请选择本次维修人员', duration: 1800 });
      return;
    }
    this.actionLoading = true;
    this.actionId = this.assignIssueId;
    this.actionText = 'approve';
    try {
      if (this.assignIssueStatus === 'open' || this.assignIssueStatus === 'assessed') {
        await reviewIssue(this.assignIssueId, true,
          '管理员审核：确认病害属实，风险等级' + this.assignIssueRisk + '，同意派单处置。');
      }
      await assignIssue(this.assignIssueId, this.selectedAssignee, 24);
      promptAction.showToast({
        message: '已通过并派单给' + this.assigneeName() + ' · 24小时',
        duration: 2200
      });
      this.assignIssueId = '';
      this.assignIssueTitle = '';
      this.assignIssueRisk = '';
      this.assignIssueRiskLevel = '';
      this.assignIssueStatus = '';
      await this.load();
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: '处理失败：' + err.message, duration: 2500 });
      await this.load();
    } finally {
      this.actionLoading = false;
      this.actionId = '';
      this.actionText = '';
    }
  }

  async markNoRepair(issue: RoadIssue): Promise<void> {
    if (this.actionLoading) return;
    this.actionLoading = true;
    this.actionId = issue.id;
    this.actionText = 'ignore';
    try {
      await reviewIssue(issue.id, false,
        '管理员审核：结合 YOLO 与大模型双检证据，判定当前无需维修。');
      promptAction.showToast({
        message: '已判定无需维修，问题已归档',
        duration: 2200
      });
      await this.load();
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: '审核失败：' + err.message, duration: 2500 });
    } finally {
      this.actionLoading = false;
      this.actionId = '';
      this.actionText = '';
    }
  }

  private aiText(issue: RoadIssue): string {
    if (issue.aiVerdict === 'confirm') return 'AI 确认属实';
    if (issue.aiVerdict === 'reject') return 'AI 判定误报';
    if (issue.aiVerdict === 'uncertain') return 'AI 存疑';
    return 'AI 复核中';
  }

  private triggerText(issue: RoadIssue): string {
    if (issue.aiVerdict === 'uncertain') return '存疑待核';
    if (issue.aiVerdict === 'reject' && !this.noYoloEvidence(issue)) return '双检冲突';
    if (issue.aiVerdict === 'confirm') return this.noYoloEvidence(issue) ? 'AI 单方检出' : '双检一致待派单';
    return 'AI 复核中';
  }

  private noYoloEvidence(issue: RoadIssue): boolean {
    const noYoloTarget = issue.detectionCount !== undefined && issue.detectionCount === 0;
    const noYoloClass = (issue.detectedClasses === undefined || issue.detectedClasses === null
      || issue.detectedClasses.length === 0)
      && (issue.className === undefined || issue.className === null || issue.className.length === 0);
    return noYoloTarget || noYoloClass;
  }

  private isEligibleForReview(issue: RoadIssue): boolean {
    if (issue.aiVerdict === 'confirm' || issue.aiVerdict === 'uncertain') return true;
    return issue.aiVerdict === 'reject' && !this.noYoloEvidence(issue);
  }

  private isConflict(issue: RoadIssue): boolean {
    return this.noYoloEvidence(issue) || issue.aiVerdict === 'reject' || issue.aiVerdict === 'uncertain';
  }

  private categories(issue: RoadIssue): string {
    if (issue.detectedClasses !== undefined && issue.detectedClasses !== null && issue.detectedClasses.length > 0) {
      return issue.detectedClasses.map((c: string) => classLabel(c)).join(' · ');
    }
    return issue.className !== undefined && issue.className !== null && issue.className.length > 0
      ? classLabel(issue.className) : '待核实';
  }

  private risk(issue: RoadIssue): string {
    const level = issue.severity !== undefined ? issue.severity : '';
    return level.length > 0 ? riskLabel(level) : '未评估';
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
      .onClick(() => {
        this.filter = value;
        this.load();
      })
  }

  @Builder
  assignPanel() {
    Column({ space: 13 }) {
      Row() {
        Column({ space: 3 }) {
          Text(this.assignIssueStatus === 'repair' ? '确认派单' : '审核通过并派单')
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor('#18344B')
          Text(this.assignIssueTitle)
            .fontSize(10)
            .fontColor('#8295A6')
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        Text(this.assignIssueRisk)
          .fontSize(9)
          .fontColor(Color.White)
          .backgroundColor(riskColor(this.assignIssueRiskLevel))
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          .borderRadius(8)
      }
      .width('100%')

      Row()
        .width(40)
        .height(4)
        .borderRadius(2)
        .backgroundColor('#D7E3EC')

      Column({ space: 7 }) {
        Row() {
          Text('选择维修人员')
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor('#415A70')
          Blank()
          Text(this.selectedAssignee.length === 0 ? '必选' : '已选择')
            .fontSize(9)
            .fontColor(this.selectedAssignee.length === 0 ? '#B06D00' : '#11856B')
        }
        .width('100%')
        if (this.repairerList.length === 0) {
          Text('暂无处置人员，请先在管理端创建维修员账号')
            .fontSize(10)
            .fontColor('#B06D00')
            .width('100%')
            .padding(10)
            .backgroundColor('#FFF6E5')
            .borderRadius(9)
        } else {
          Row({ space: 8 }) {
            ForEach(this.repairerList, (u: UserInfo) => {
              Text(u.nickname)
                .fontSize(12)
                .fontWeight(this.selectedAssignee === u.id ? FontWeight.Medium : FontWeight.Normal)
                .fontColor(this.selectedAssignee === u.id ? Color.White : '#506A7E')
                .backgroundColor(this.selectedAssignee === u.id ? '#0B8FBE' : '#EDF4F9')
                .padding({ left: 14, right: 14, top: 9, bottom: 9 })
                .borderRadius(13)
                .onClick(() => { this.selectedAssignee = u.id; })
            }, (u: UserInfo) => u.id)
          }
          .width('100%')
        }
      }
      .width('100%')

      Row() {
        Text('处理时限')
          .fontSize(11)
          .fontColor('#415A70')
        Blank()
        Text('系统固定 24 小时')
          .fontSize(11)
          .fontWeight(FontWeight.Medium)
          .fontColor('#A56700')
          .backgroundColor('#FFF2D9')
          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .borderRadius(10)
      }
      .width('100%')

      Row({ space: 9 }) {
        Button('取消')
          .layoutWeight(1)
          .height(43)
          .fontSize(13)
          .fontColor('#607588')
          .backgroundColor('#EFF3F6')
          .borderRadius(11)
          .enabled(!this.actionLoading)
          .onClick(() => { this.closeAssignDialog(); })
        Button(this.actionLoading ? '提交中…' :
          (this.selectedAssignee.length === 0 ? '请选择维修员' : '确认审核并派单'))
          .layoutWeight(1.45)
          .height(43)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(Color.White)
          .backgroundColor(this.selectedAssignee.length === 0 ? '#93B7C7' : '#0B8FBE')
          .borderRadius(11)
          .enabled(!this.actionLoading && this.selectedAssignee.length > 0)
          .onClick(() => { this.confirmApproveAndAssign(); })
      }
      .width('100%')
    }
    .width('92%')
    .padding({ left: 18, right: 18, top: 14, bottom: 18 })
    .backgroundColor(Color.White)
    .borderRadius({ topLeft: 22, topRight: 22, bottomLeft: 18, bottomRight: 18 })
    .shadow({ radius: 30, color: '#33101F32', offsetY: -4 })
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
      Row() {
        Text('风险审核')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#142B41')
        Text('共 ' + this.total.toString() + ' 项')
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
      .padding({ left: 16, right: 16, top: 16, bottom: 11 })

      Column({ space: 8 }) {
        Row() {
          Row({ space: 6 }) {
            Row().width(6).height(6).borderRadius(3).backgroundColor('#1CB7D1')
            Text('双检审核规则')
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor('#27445B')
          }
          Blank()
          Text('单方检出与结论冲突转人工')
            .fontSize(9)
            .fontColor('#7E94A6')
        }
        .width('100%')

        Text('审核规则：双检一致确认时自动派单；AI单方检出、双检冲突或存疑时进入人工审核')
          .fontSize(9)
          .fontColor('#8194A5')
          .lineHeight(15)
          .width('100%')
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 10, bottom: 10 })
      .margin({ left: 14, right: 14, bottom: 10 })
      .backgroundColor('#F8FBFE')
      .borderRadius(14)
      .border({ width: 1, color: '#E2EDF5' })

      Row({ space: 7 }) {
        this.filterButton('待审核', 'pending')
        this.filterButton('待派单', 'repair')
        this.filterButton('全部', 'all')
      }
      .width('100%')
      .padding({ left: 16, right: 16, bottom: 11 })

      if (this.issues.length === 0 && !this.loading) {
        Column({ space: 9 }) {
          Row()
            .width(54)
            .height(54)
            .borderRadius(17)
            .backgroundColor('#E8F7FB')
            .border({ width: 1, color: '#CDEBF3' })
          Text('当前没有待处理的风险')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor('#71869A')
          Text('双检一致的目标已自动派单，不再占用人工审核队列')
            .fontSize(10)
            .fontColor('#96A7B6')
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 11 }) {
          ForEach(this.issues, (issue: RoadIssue) => {
            ListItem() {
              Column() {
                Row() {
                  Text(this.categories(issue))
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .fontColor('#17334B')
                    .layoutWeight(1)
                    .maxLines(1)
                  Text(this.triggerText(issue))
                    .fontSize(9)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.isConflict(issue) ? '#A56700' : '#087C99')
                    .backgroundColor(this.isConflict(issue) ? '#FFF2D9' : '#E5F7FB')
                    .padding({ left: 7, right: 7, top: 3, bottom: 3 })
                    .borderRadius(8)
                }
                .width('100%')

                Row({ space: 11 }) {
                  if (issue.imageUrl !== undefined && issue.imageUrl.length > 0) {
                    Image(imageUrl(issue.imageUrl))
                      .width(82)
                      .height(82)
                      .borderRadius(12)
                      .objectFit(ImageFit.Cover)
                      .border({ width: 1, color: '#E1EBF3' })
                      .onClick(() => { this.openEvidence(issue); })
                  }
                  Column({ space: 6 }) {
                    Text(issue.title)
                      .fontSize(11)
                      .fontWeight(FontWeight.Medium)
                      .fontColor('#314B62')
                      .maxLines(2)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .width('100%')
                    Text(issue.location !== undefined && issue.location.length > 0
                      ? issue.location : '未标注点位')
                      .fontSize(9)
                      .fontColor('#8B9DAD')
                      .maxLines(1)
                      .width('100%')
                    Row({ space: 5 }) {
                      Text(this.risk(issue))
                        .fontSize(8)
                        .fontColor(Color.White)
                        .backgroundColor(riskColor(issue.severity !== undefined ? issue.severity : ''))
                        .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                        .borderRadius(6)
                      Text(this.aiText(issue))
                        .fontSize(8)
                        .fontColor(issue.aiVerdict === 'reject' ? '#65788A' :
                          (issue.aiVerdict === 'uncertain' ? '#B06D00' : '#0C8067'))
                        .backgroundColor('#F0F5F8')
                        .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                        .borderRadius(6)
                      Text(issueStatusLabel(issue.status))
                        .fontSize(8)
                        .fontColor('#64798C')
                    }
                    .width('100%')
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                }
                .width('100%')
                .margin({ top: 10 })
                .onClick(() => { this.openEvidence(issue); })

                if (issue.aiReason !== undefined && issue.aiReason.length > 0) {
                  Text('AI 研判 · ' + issue.aiReason)
                    .fontSize(9)
                    .fontColor(this.isConflict(issue) ? '#875D17' : '#536F83')
                    .lineHeight(15)
                    .maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                    .padding({ left: 9, right: 9, top: 7, bottom: 7 })
                    .margin({ top: 8 })
                    .backgroundColor(this.isConflict(issue) ? '#FFF8E9' : '#F2F8FC')
                    .borderRadius(9)
                }

                Row({ space: 7 }) {
                  Button('查看证据')
                    .height(37)
                    .fontSize(10)
                    .fontColor('#24627B')
                    .backgroundColor('#EDF6FA')
                    .borderRadius(10)
                    .onClick(() => { this.openEvidence(issue); })
                  Blank()
                  if (issue.status === 'open' || issue.status === 'assessed') {
                    Button(this.isBusy(issue, 'ignore') ? '处理中…' : '无需维修')
                      .height(37)
                      .fontSize(10)
                      .fontColor('#6A7B8B')
                      .backgroundColor('#F1F4F7')
                      .borderRadius(10)
                      .enabled(!this.actionLoading)
                      .onClick(() => { this.markNoRepair(issue); })
                  }
                  if (issue.status === 'open' || issue.status === 'assessed' || issue.status === 'repair') {
                    Button(this.isBusy(issue, 'approve') ? '处理中…' :
                      (issue.status === 'repair' ? '立即派单' : '通过并派单'))
                      .height(37)
                      .fontSize(10)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(Color.White)
                      .backgroundColor('#0B8FBE')
                      .borderRadius(10)
                      .enabled(!this.actionLoading)
                      .onClick(() => { this.openAssignDialog(issue); })
                  }
                }
                .width('100%')
                .margin({ top: 10 })
              }
              .width('100%')
              .padding(13)
              .backgroundColor(Color.White)
              .borderRadius(16)
              .border({ width: 1, color: this.isConflict(issue) ? '#F4D99B' : '#E4EDF4' })
              .shadow({ radius: 14, color: '#0C173A56', offsetY: 5 })
            }
          }, (issue: RoadIssue) => issue.id)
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

      if (this.assignIssueId.length > 0) {
        Column() {
          Blank()
          this.assignPanel()
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#73101E2D')
        .justifyContent(FlexAlign.End)
      }
    }
    .width('100%')
    .height('100%')
  }
}
