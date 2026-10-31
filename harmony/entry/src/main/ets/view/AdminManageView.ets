import { promptAction } from '@kit.ArkUI';
import { picker } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import {
  cameras as fetchCameras, registerCamera, cameraAction, deleteCamera,
  knowledgeStats, knowledgeDocuments, uploadKnowledge, deleteKnowledge,
  reindexKnowledge, searchKnowledge, clearToken
} from '../common/ApiClient';
import {
  CameraDevice, KnowledgeDocument, KnowledgeHit, KnowledgeStats
} from '../model/Types';
import { router } from '@kit.ArkUI';

@Component
export struct AdminManageView {
  @Prop @Watch('onTick') tick: number = 0;
  @State section: string = 'devices';
  @State loading: boolean = false;
  @State cameraList: CameraDevice[] = [];
  @State showAddCamera: boolean = false;
  @State cameraCode: string = '';
  @State cameraName: string = '';
  @State cameraLocation: string = '';
  @State connectionType: string = 'push';
  @State sourceUrl: string = '';
  @State sourceUsername: string = '';
  @State sourcePassword: string = '';

  @State ragStats: KnowledgeStats | null = null;
  @State documents: KnowledgeDocument[] = [];
  @State knowledgeQuery: string = '';
  @State knowledgeHits: KnowledgeHit[] = [];
  @State knowledgeUri: string = '';
  @State knowledgeTitle: string = '';
  @State busy: boolean = false;

  aboutToAppear(): void {
    this.loadCameras();
  }
  onTick(): void {
    if (this.section === 'devices') this.loadCameras();
    else this.loadKnowledge();
  }

  async loadCameras(): Promise<void> {
    this.loading = true;
    try {
      this.cameraList = await fetchCameras();
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2200 });
    }
    this.loading = false;
  }

  async loadKnowledge(): Promise<void> {
    this.loading = true;
    try {
      const results = await Promise.all([knowledgeStats(), knowledgeDocuments()]);
      this.ragStats = results[0];
      this.documents = results[1];
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2200 });
    }
    this.loading = false;
  }

  private connectionLabel(type: string | undefined): string {
    if (type === 'rtsp') return 'RTSP';
    if (type === 'http') return 'HTTP';
    return '模拟推流';
  }

  async addCamera(): Promise<void> {
    if (!this.cameraCode.trim() || !this.cameraName.trim()) {
      promptAction.showToast({ message: '设备编号和名称不能为空', duration: 1800 });
      return;
    }
    if (this.connectionType !== 'push' && !this.sourceUrl.trim()) {
      promptAction.showToast({ message: '请填写视频源地址', duration: 1800 });
      return;
    }
    const camera: CameraDevice = {
      id: '', cameraCode: this.cameraCode.trim(), name: this.cameraName.trim(),
      location: this.cameraLocation.trim(), status: 'offline',
      connectionType: this.connectionType,
      sourceUrl: this.connectionType === 'push' ? undefined : this.sourceUrl.trim(),
      sourceUsername: this.sourceUsername.trim(),
      sourcePassword: this.sourcePassword
    };
    this.busy = true;
    try {
      await registerCamera(camera);
      promptAction.showToast({ message: '摄像头已录入', duration: 1800 });
      this.showAddCamera = false;
      this.cameraCode = '';
      this.cameraName = '';
      this.cameraLocation = '';
      this.sourceUrl = '';
      this.sourceUsername = '';
      this.sourcePassword = '';
      await this.loadCameras();
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2200 });
    }
    this.busy = false;
  }

  async doCameraAction(camera: CameraDevice, action: string): Promise<void> {
    this.busy = true;
    try {
      await cameraAction(camera.id, action);
      promptAction.showToast({ message: action === 'start' ? '已启动采集' : '已停止采集', duration: 1800 });
      await this.loadCameras();
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2200 });
    }
    this.busy = false;
  }

  async removeCamera(camera: CameraDevice): Promise<void> {
    this.busy = true;
    try {
      await deleteCamera(camera.id);
      promptAction.showToast({ message: '设备已删除', duration: 1800 });
      await this.loadCameras();
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2200 });
    }
    this.busy = false;
  }

  async pickKnowledgeFile(): Promise<void> {
    try {
      const documentPicker = new picker.DocumentViewPicker();
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['.pdf', '.docx', '.md', '.markdown', '.txt'];
      const uris = await documentPicker.select(options);
      if (uris.length > 0) this.knowledgeUri = uris[0];
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: '选择文档失败：' + err.message, duration: 2200 });
    }
  }

  async uploadDoc(): Promise<void> {
    if (!this.knowledgeUri) {
      promptAction.showToast({ message: '请先选择知识文档', duration: 1800 });
      return;
    }
    this.busy = true;
    try {
      await uploadKnowledge(this.knowledgeUri, this.knowledgeTitle.trim());
      promptAction.showToast({ message: '文档已导入并建立索引', duration: 2200 });
      this.knowledgeUri = '';
      this.knowledgeTitle = '';
      await this.loadKnowledge();
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2500 });
    }
    this.busy = false;
  }

  async removeDoc(doc: KnowledgeDocument): Promise<void> {
    this.busy = true;
    try {
      await deleteKnowledge(doc.id);
      promptAction.showToast({ message: '知识文档已删除', duration: 1800 });
      await this.loadKnowledge();
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2200 });
    }
    this.busy = false;
  }

  async rebuildIndex(): Promise<void> {
    this.busy = true;
    try {
      const chunks = await reindexKnowledge();
      promptAction.showToast({ message: '索引重建完成，共 ' + chunks.toString() + ' 个分块', duration: 2200 });
      await this.loadKnowledge();
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2500 });
    }
    this.busy = false;
  }

  async doSearch(): Promise<void> {
    if (!this.knowledgeQuery.trim()) return;
    this.busy = true;
    try {
      this.knowledgeHits = await searchKnowledge(this.knowledgeQuery.trim());
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2200 });
    }
    this.busy = false;
  }

  @Builder
  sectionButton(text: string, value: string) {
    Text(text)
      .fontSize(12)
      .fontWeight(this.section === value ? FontWeight.Bold : FontWeight.Medium)
      .fontColor(this.section === value ? Color.White : '#60768A')
      .textAlign(TextAlign.Center)
      .layoutWeight(1)
      .height(38)
      .borderRadius(10)
      .backgroundColor(this.section === value ? '#0D93C5' : Color.Transparent)
      .onClick(() => {
        this.section = value;
        if (value === 'devices') this.loadCameras();
        else this.loadKnowledge();
      })
  }

  @Builder
  deviceCard(camera: CameraDevice) {
    Column({ space: 9 }) {
      Row() {
        Column({ space: 4 }) {
          Row({ space: 7 }) {
            Text(camera.name)
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor('#1C344A')
            Text(this.connectionLabel(camera.connectionType))
              .fontSize(9)
              .fontColor('#0D89AE')
              .backgroundColor('#E6F7FB')
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .borderRadius(6)
          }
          Text(camera.cameraCode + ' · ' + (camera.location !== undefined ? camera.location : ''))
            .fontSize(9)
            .fontColor('#8C9EAE')
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        Text(camera.status === 'online' ? '在线' : '离线')
          .fontSize(9)
          .fontColor(camera.status === 'online' ? '#168B66' : '#8091A1')
          .backgroundColor(camera.status === 'online' ? '#E5F8F1' : '#EEF3F7')
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          .borderRadius(8)
      }
      .width('100%')
      Row() {
        Text('累计 ' + (camera.totalUploads === undefined ? 0 : camera.totalUploads).toString() + ' 帧')
          .fontSize(9)
          .fontColor('#8799AA')
        Blank()
        if (camera.connectionType !== 'push') {
          Button('测试')
            .height(30)
            .fontSize(10)
            .backgroundColor('#EEF4F9')
            .fontColor('#587084')
            .borderRadius(8)
            .onClick(() => { this.doCameraAction(camera, 'test'); })
          Button('连接')
            .height(30)
            .fontSize(10)
            .backgroundColor('#E6F7FB')
            .fontColor('#0B88AD')
            .borderRadius(8)
            .margin({ left: 6 })
            .onClick(() => { this.doCameraAction(camera, 'start'); })
          Button('停止')
            .height(30)
            .fontSize(10)
            .backgroundColor('#FFF3E8')
            .fontColor('#B46C0D')
            .borderRadius(8)
            .margin({ left: 6 })
            .onClick(() => { this.doCameraAction(camera, 'stop'); })
        }
        Button('删除')
          .height(30)
          .fontSize(10)
          .backgroundColor('#FFF0F2')
          .fontColor('#C14455')
          .borderRadius(8)
          .margin({ left: 6 })
          .onClick(() => { this.removeCamera(camera); })
      }
      .width('100%')
    }
    .width('100%')
    .padding(13)
    .backgroundColor(Color.White)
    .borderRadius(15)
    .border({ width: 1, color: '#E7EFF6' })
    .shadow({ radius: 14, color: '#0D173A56', offsetY: 5 })
  }

  @Builder
  knowledgeCard() {
    Column({ space: 11 }) {
      Row({ space: 9 }) {
        Column() {
          Text((this.ragStats === null ? 0 : (this.ragStats as KnowledgeStats).documents).toString())
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor('#19344B')
          Text('知识文档').fontSize(9).fontColor('#8B9EAE')
        }
        .layoutWeight(1)
        Column() {
          Text((this.ragStats === null ? 0 : (this.ragStats as KnowledgeStats).chunks).toString())
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor('#0B93B7')
          Text('知识分块').fontSize(9).fontColor('#8B9EAE')
        }
        .layoutWeight(1)
        Column() {
          Text((this.ragStats === null ? 0 : (this.ragStats as KnowledgeStats).vectors).toString())
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor('#15976B')
          Text('已向量化').fontSize(9).fontColor('#8B9EAE')
        }
        .layoutWeight(1)
      }
      .width('100%')

      Column({ space: 7 }) {
        Text(this.knowledgeUri.length > 0 ? '已选择知识文档' : '选择 PDF / Word / Markdown / TXT')
          .fontSize(11)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.knowledgeUri.length > 0 ? '#0B8DAA' : '#61768A')
        Text(this.knowledgeUri.length > 0 ? '文件已就绪，可补充标题后导入' : '导入后自动分块并生成向量索引')
          .fontSize(9)
          .fontColor('#93A4B3')
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding(12)
      .backgroundColor('#F4F9FC')
      .borderRadius(11)
      .onClick(() => { this.pickKnowledgeFile(); })

      TextInput({ placeholder: '文档标题（可选）', text: this.knowledgeTitle })
        .height(42)
        .backgroundColor('#F4F8FC')
        .borderRadius(9)
        .fontSize(11)
        .onChange((v: string) => { this.knowledgeTitle = v; })
      Row({ space: 8 }) {
        Button(this.busy ? '处理中…' : '导入并索引')
          .layoutWeight(1)
          .height(38)
          .fontSize(11)
          .backgroundColor('#0D93C5')
          .borderRadius(9)
          .enabled(!this.busy)
          .onClick(() => { this.uploadDoc(); })
        Button('重建索引')
          .height(38)
          .fontSize(11)
          .backgroundColor('#EDF4F9')
          .fontColor('#557085')
          .borderRadius(9)
          .enabled(!this.busy)
          .onClick(() => { this.rebuildIndex(); })
      }
      .width('100%')

      Row({ space: 7 }) {
        TextInput({ placeholder: '测试知识检索，如：坑槽处置和时限', text: this.knowledgeQuery })
          .layoutWeight(1)
          .height(40)
          .backgroundColor('#F4F8FC')
          .borderRadius(9)
          .fontSize(11)
          .onChange((v: string) => { this.knowledgeQuery = v; })
        Button('检索')
          .height(40)
          .fontSize(11)
          .backgroundColor('#0D93C5')
          .borderRadius(9)
          .onClick(() => { this.doSearch(); })
      }
      .width('100%')

      ForEach(this.knowledgeHits, (hit: KnowledgeHit, index: number) => {
        Column({ space: 4 }) {
          Row() {
            Text('0' + (index + 1).toString())
              .fontSize(9)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0A9BBC')
            Text(hit.title)
              .fontSize(10)
              .fontWeight(FontWeight.Medium)
              .fontColor('#2A455B')
              .layoutWeight(1)
              .margin({ left: 7 })
            Text((hit.score * 100).toFixed(0) + '%')
              .fontSize(10)
              .fontColor('#0B91B3')
          }
          .width('100%')
          Text(hit.content)
            .fontSize(9)
            .fontColor('#74889A')
            .lineHeight(15)
            .maxLines(4)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
        .width('100%')
        .padding(10)
        .backgroundColor('#F8FBFD')
        .borderRadius(9)
      }, (hit: KnowledgeHit) => hit.chunkId)

      ForEach(this.documents, (doc: KnowledgeDocument) => {
        Row() {
          Column({ space: 3 }) {
            Text(doc.title).fontSize(11).fontWeight(FontWeight.Medium).fontColor('#294258')
            Text(doc.filename + ' · ' + doc.chunkCount.toString() + ' 块')
              .fontSize(9)
              .fontColor('#93A4B3')
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          Text(doc.status === 'ready' ? '已就绪' : '失败')
            .fontSize(9)
            .fontColor(doc.status === 'ready' ? '#168B66' : '#C14455')
          Text('删除')
            .fontSize(9)
            .fontColor('#C14455')
            .margin({ left: 10 })
            .onClick(() => { this.removeDoc(doc); })
        }
        .width('100%')
        .padding({ top: 9, bottom: 9 })
        .border({ width: { bottom: 0.5 }, color: '#ECF1F5' })
      }, (doc: KnowledgeDocument) => doc.id)
    }
    .width('100%')
    .padding(14)
    .backgroundColor(Color.White)
    .borderRadius(16)
    .border({ width: 1, color: '#E7EFF6' })
    .shadow({ radius: 15, color: '#0D173A56', offsetY: 5 })
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Column({ space: 3 }) {
            Text('管理中心')
              .fontSize(19)
              .fontWeight(FontWeight.Bold)
              .fontColor('#142B41')
            Text('摄像头接入 · RAG 知识库 · 系统账户')
              .fontSize(10)
              .fontColor('#8498AA')
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          Text('刷新')
            .fontSize(11)
            .fontColor('#0D8FB8')
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .backgroundColor('#E8F7FB')
            .borderRadius(12)
            .onClick(() => {
              if (this.section === 'devices') this.loadCameras();
              else this.loadKnowledge();
            })
        }
        .width('100%')

        Row() {
          this.sectionButton('监控设备', 'devices')
          this.sectionButton('知识库', 'knowledge')
        }
        .width('100%')
        .padding(4)
        .backgroundColor('#EAF1F7')
        .borderRadius(12)

        if (this.section === 'devices') {
          Row() {
            Text('已接入 ' + this.cameraList.length.toString() + ' 台设备')
              .fontSize(11)
              .fontColor('#61778A')
              .layoutWeight(1)
            Button(this.showAddCamera ? '取消' : '+ 录入设备')
              .height(34)
              .fontSize(11)
              .backgroundColor('#0D93C5')
              .borderRadius(9)
              .onClick(() => { this.showAddCamera = !this.showAddCamera; })
          }
          .width('100%')

          if (this.showAddCamera) {
            Column({ space: 9 }) {
              TextInput({ placeholder: '设备编号，如 CAM-001', text: this.cameraCode })
                .height(40).backgroundColor('#F4F8FC').borderRadius(9).fontSize(11)
                .onChange((v: string) => { this.cameraCode = v; })
              TextInput({ placeholder: '设备名称', text: this.cameraName })
                .height(40).backgroundColor('#F4F8FC').borderRadius(9).fontSize(11)
                .onChange((v: string) => { this.cameraName = v; })
              TextInput({ placeholder: '安装位置', text: this.cameraLocation })
                .height(40).backgroundColor('#F4F8FC').borderRadius(9).fontSize(11)
                .onChange((v: string) => { this.cameraLocation = v; })
              Row({ space: 7 }) {
                this.filterButton('模拟推流', 'push')
                this.filterButton('RTSP', 'rtsp')
                this.filterButton('HTTP', 'http')
              }
              .width('100%')
              if (this.connectionType !== 'push') {
                TextInput({ placeholder: 'rtsp:// 或 http:// 视频源地址', text: this.sourceUrl })
                  .height(40).backgroundColor('#F4F8FC').borderRadius(9).fontSize(11)
                  .onChange((v: string) => { this.sourceUrl = v; })
                TextInput({ placeholder: '摄像头用户名（可选）', text: this.sourceUsername })
                  .height(40).backgroundColor('#F4F8FC').borderRadius(9).fontSize(11)
                  .onChange((v: string) => { this.sourceUsername = v; })
                TextInput({ placeholder: '摄像头密码（可选）', text: this.sourcePassword })
                  .type(InputType.Password).height(40).backgroundColor('#F4F8FC').borderRadius(9).fontSize(11)
                  .onChange((v: string) => { this.sourcePassword = v; })
              }
              Button('保存设备')
                .width('100%').height(40).fontSize(12).backgroundColor('#0D93C5').borderRadius(9)
                .enabled(!this.busy).onClick(() => { this.addCamera(); })
            }
            .width('100%').padding(13).backgroundColor(Color.White).borderRadius(15)
            .border({ width: 1, color: '#E7EFF6' })
          }

          ForEach(this.cameraList, (camera: CameraDevice) => {
            this.deviceCard(camera)
          }, (camera: CameraDevice) => camera.id)
        } else {
          this.knowledgeCard()
        }

        Column({ space: 9 }) {
          Text('账户与安全')
            .fontSize(11)
            .fontWeight(FontWeight.Bold)
            .fontColor('#455D72')
            .width('100%')
          Button('退出登录')
            .width('100%')
            .height(42)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor('#C13E51')
            .backgroundColor('#FFF0F2')
            .border({ width: 1, color: '#F5CDD3' })
            .borderRadius(11)
            .onClick(() => {
              clearToken();
              router.replaceUrl({ url: 'pages/LoginPage' });
            })
        }
        .width('100%')
        .padding(14)
        .backgroundColor(Color.White)
        .borderRadius(15)
        .border({ width: 1, color: '#E7EFF6' })
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 14, bottom: 18 })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
    .backgroundColor('#F1F5FA')
  }

  @Builder
  filterButton(text: string, value: string) {
    Text(text)
      .fontSize(10)
      .fontColor(this.connectionType === value ? Color.White : '#61768A')
      .backgroundColor(this.connectionType === value ? '#0C90BE' : '#EDF4F9')
      .padding({ left: 10, right: 10, top: 5, bottom: 5 })
      .borderRadius(12)
      .onClick(() => { this.connectionType = value; })
  }
}
