import { promptAction } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { statsOverview, isLoggedIn } from '../common/ApiClient';
import { StatsOverview } from '../model/Types';

@Component
export struct AdminDashboardView {
  @Prop @Watch('onTick') tick: number = 0;
  @State stats: StatsOverview | null = null;
  @State loading: boolean = false;
  @State totalRecords: number = 0;
  @State totalIssues: number = 0;
  @State totalOrders: number = 0;
  @State totalUsers: number = 0;
  @State riskLow: number = 0;
  @State riskMedium: number = 0;
  @State riskHigh: number = 0;
  @State riskCritical: number = 0;
  @State issuePending: number = 0;
  @State issueRepair: number = 0;
  @State issueProcessing: number = 0;
  @State riskValues: number[] = [0, 0, 0, 0];
  @State issueValues: number[] = [0, 0, 0];

  aboutToAppear(): void { this.load(); }
  onTick(): void { this.load(); }

  async load(): Promise<void> {
    if (!isLoggedIn()) return;
    this.loading = true;
    try {
      this.stats = await statsOverview();
      const data = this.stats as StatsOverview;
      this.totalRecords = data.totalRecords;
      this.totalIssues = data.totalIssues;
      this.totalOrders = data.totalOrders;
      this.totalUsers = data.totalUsers;
      this.riskLow = this.number(data.recordsByRisk, 'low');
      this.riskMedium = this.number(data.recordsByRisk, 'medium');
      this.riskHigh = this.number(data.recordsByRisk, 'high');
      this.riskCritical = this.number(data.recordsByRisk, 'critical');
      this.issuePending = this.number(data.issuesByStatus, 'open') +
        this.number(data.issuesByStatus, 'assessed');
      this.issueRepair = this.number(data.issuesByStatus, 'repair');
      this.issueProcessing = this.number(data.issuesByStatus, 'assigned') +
        this.number(data.issuesByStatus, 'processing');
      this.riskValues = [this.riskLow, this.riskMedium, this.riskHigh, this.riskCritical];
      this.issueValues = [this.issuePending, this.issueRepair, this.issueProcessing];
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2200 });
    }
    this.loading = false;
  }

  private number(map: Record<string, number> | undefined, key: string): number {
    if (map === undefined || map === null) return 0;
    const value = map[key];
    return value === undefined ? 0 : value;
  }

  build() {
    Scroll() {
      Column({ space: 13 }) {
        Column() {
          Row() {
            Column({ space: 4 }) {
              Text('全域运行态势')
                .fontSize(19)
                .fontWeight(FontWeight.Bold)
                .fontColor('#F3FAFF')
              Text('监测 · 研判 · 处置 · 闭环')
                .fontSize(10)
                .fontColor('#7FA2BB')
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            Row({ space: 5 }) {
              Row().width(6).height(6).borderRadius(3).backgroundColor('#2EE0AA')
              Text('实时')
                .fontSize(9)
                .fontColor('#87DEC5')
            }
            .padding({ left: 8, right: 8, top: 4, bottom: 4 })
            .backgroundColor('#1110A17A')
            .borderRadius(10)
          }
          .width('100%')

          if (this.stats !== null) {
            Row() {
              Text(this.totalRecords.toString())
                .fontSize(32)
                .fontWeight(FontWeight.Bold)
                .fontColor('#5DE1EC')
              Text('帧巡检数据已接入')
                .fontSize(10)
                .fontColor('#7895AB')
                .margin({ left: 8, top: 12 })
            }
            .width('100%')
            .margin({ top: 18 })
          }
        }
        .width('100%')
        .padding(18)
        .borderRadius(18)
        .linearGradient({
          angle: 125,
          colors: [['#08182A', 0.0], ['#0E2942', 0.68], ['#10364E', 1.0]]
        })
        .shadow({ radius: 20, color: '#180B2035', offsetY: 7 })

        Row({ space: 10 }) {
          AdminMetricCard({ label: '检测记录', value: this.totalRecords, color: '#1AAECB', unit: '条' })
          AdminMetricCard({ label: '病害问题', value: this.totalIssues, color: '#E39A28', unit: '项' })
        }
        .width('100%')
        Row({ space: 10 }) {
          AdminMetricCard({ label: '处置工单', value: this.totalOrders, color: '#7A6BEF', unit: '个' })
          AdminMetricCard({ label: '系统用户', value: this.totalUsers, color: '#22A77B', unit: '人' })
        }
        .width('100%')

        Row({ space: 10 }) {
          AdminDistributionCard({ title: '风险分布',
            names: ['无风险', '中风险', '高风险', '严重'],
            values: this.riskValues,
            colors: ['#22B37B', '#E5A32C', '#E26658', '#C8373F'] })
          AdminDistributionCard({ title: '问题状态',
            names: ['待审核', '待派单', '处理中'],
            values: this.issueValues,
            colors: ['#E4A32B', '#2D91D0', '#7A6BEF'] })
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)

        Text(this.loading ? '正在同步管理数据…' : '数据自动同步 · 下拉切换页面可刷新')
          .fontSize(9)
          .fontColor('#91A2B2')
          .width('100%')
          .textAlign(TextAlign.Center)
          .margin({ top: 3, bottom: 14 })
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 14, bottom: 18 })
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .backgroundColor('#F1F5FA')
  }
}

@Component
struct AdminMetricCard {
  @Prop label: string = '';
  @Prop value: number = 0;
  @Prop color: string = '#1AAECB';
  @Prop unit: string = '';

  build() {
    Column({ space: 4 }) {
      Text(this.label).fontSize(10).fontColor('#8295A7')
      Row() {
        Text(this.value.toString())
          .fontSize(25)
          .fontWeight(FontWeight.Bold)
          .fontColor('#173047')
        Text(this.unit)
          .fontSize(10)
          .fontColor('#91A2B2')
          .margin({ left: 3, top: 8 })
      }
      Row().width(24).height(3).borderRadius(2).backgroundColor(this.color)
    }
    .alignItems(HorizontalAlign.Start)
    .layoutWeight(1)
    .padding(14)
    .backgroundColor(Color.White)
    .borderRadius(15)
    .border({ width: 1, color: '#E7EFF6' })
    .shadow({ radius: 14, color: '#0C173A56', offsetY: 5 })
  }
}

@Component
struct AdminDistributionCard {
  @Prop title: string = '';
  @Prop names: string[] = [];
  @Prop values: number[] = [];
  @Prop colors: string[] = [];

  build() {
    Column() {
      Text(this.title)
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor('#1B344A')
        .width('100%')
      ForEach(this.names, (name: string, index: number) => {
        Row() {
          Row().width(7).height(7).borderRadius(4).backgroundColor(this.colors[index])
          Text(name).fontSize(11).fontColor('#526A7E').layoutWeight(1).margin({ left: 7 })
          Text(this.values[index].toString())
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor('#253E55')
        }
        .width('100%')
        .padding({ top: 8, bottom: 4 })
      }, (name: string) => name)
    }
    .layoutWeight(1)
    .padding(15)
    .backgroundColor(Color.White)
    .borderRadius(16)
    .border({ width: 1, color: '#E7EFF6' })
    .shadow({ radius: 15, color: '#0C173A56', offsetY: 5 })
  }
}
