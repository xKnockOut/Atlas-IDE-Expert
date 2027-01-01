/// <summary>Karte „Neu in Atlas“: neue Funktionen mit Taste, Erklärung, Schalter und „Ausprobieren“.</summary>
/// <remarks>
/// Karte „Neu in Atlas“ der Willkommensseite (#756), ohne Open Tools API.
/// Je neue Funktion eine Zeile: Titel, Tastenkürzel mit tatsächlicher
/// Belegung, ein Satz Erklärung, Schalter für die zugehörige Einstellung und
/// „Ausprobieren“. Bei mehreren Versionen (Sprung über Versionen, „Alle
/// Versionen“) steht je Version eine Überschrift; in „Alle Versionen“ lässt
/// sich jede Version mit einem Klick auf- und zuklappen, aufgeklappt ist
/// zunächst die neueste. Unten „Gelesen“ (nach einem Update) bzw.
/// „Schließen“. Das Kontextmenü (TAtlasWhatsNewMenu, auch für den Frame
/// „Atlas“ und den Kopf) bietet „Neuigkeiten dieser Version zeigen“ und
/// „Alle Versionen“.
/// Daten und Aktionen kommen über IAtlasWhatsNewSource aus der IDE-Schicht.
/// Klicks rufen die Quelle über die Nachrichtenschleife auf: Die Quelle baut
/// die Karte daraufhin neu, und ein Steuerelement darf nicht in seinem eigenen
/// Klick freigegeben werden.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.WhatsNew;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Vcl.Graphics,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Rules;

type
  /// <summary>Kontextmenü mit „Neuigkeiten dieser Version zeigen“ und „Alle Versionen“.</summary>
  TAtlasWhatsNewMenu = class(TPopupMenu)
  private
    FSource: IAtlasWhatsNewSource;
    FCurrentItem: TMenuItem;
    FAllItem: TMenuItem;
    /// <summary>Klick auf eine Ansicht: über die Nachrichtenschleife an die Quelle.</summary>
    procedure ItemClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>„Neuigkeiten dieser Version“.</summary>
    property CurrentItem: TMenuItem read FCurrentItem;
    /// <summary>„Alle Versionen“.</summary>
    property AllItem: TMenuItem read FAllItem;
    /// <summary>Empfängt die Wahl (über die Nachrichtenschleife); nil = Menü ohne Wirkung.</summary>
    property Source: IAtlasWhatsNewSource read FSource write FSource;
  end;

  /// <summary>Steuerelemente einer Zeile; Switch und TryButton sind nil, wenn die Zeile keine hat.</summary>
  TAtlasWhatsNewRow = record
    Version: string;
    Item: TAtlasWhatsNewItem;
    /// <summary>Überschrift „Experimentell“ vor der ersten experimentellen Zeile (#834); sonst nil.</summary>
    Section: TLabel;
    Title: TLabel;
    Key: TLabel;
    Text: TLabel;
    Switch: TCheckBox;
    TryButton: TButton;
  end;

  TAtlasWelcomeWhatsNewFrame = class(TAtlasWelcomeSectionFrame)
  public const
    cIndent = 8;
    cRowGap = 10;
    cSwitchWidth = 52;
    cTryWidth = 100;
    cButtonHeight = 24;
  private
    FRules: IAtlasWelcomeStatusRules;
    FSource: IAtlasWhatsNewSource;
    FMenu: TAtlasWhatsNewMenu;
    FScroll: TScrollBox;
    FControls: TObjectList<TControl>;
    FRows: TArray<TAtlasWhatsNewRow>;
    FHeadings: TArray<TLabel>;
    FHeadingVersions: TArray<string>;
    FDismiss: TButton;
    FVersions: TAtlasWhatsNewVersions;
    FView: TAtlasWhatsNewView;
    FExpanded: TDictionary<string, Boolean>;
    FContentHeight: Integer;
    FUpdating: Boolean;
    FArranging: Boolean;
    /// <summary>Setzt die Quelle für Karte und Menü und füllt die Karte neu.</summary>
    procedure SetSource(const AValue: IAtlasWhatsNewSource);
    /// <summary>Entfernt alle Zeilen, Überschriften und Knöpfe.</summary>
    procedure Clear;
    /// <summary>Hängt AControl in die Scrollfläche und merkt es zum Aufräumen.</summary>
    function Add<T: TControl>(AControl: T): T;
    /// <summary>Baut Überschriften und Zeilen der Versionen neu auf.</summary>
    procedure Build;
    /// <summary>Ordnet Überschriften, Zeilen und Knöpfe untereinander an.</summary>
    procedure Arrange;
    /// <summary>Größe geändert: neu anordnen.</summary>
    procedure ScrollResize(Sender: TObject);
    /// <summary>Klick auf eine Überschrift: Version auf- oder zuklappen.</summary>
    procedure HeadingClick(Sender: TObject);
    /// <summary>Schalter einer Zeile geändert: Einstellung setzen.</summary>
    procedure SwitchClick(Sender: TObject);
    /// <summary>„Ausprobieren“ einer Zeile.</summary>
    procedure TryClick(Sender: TObject);
    /// <summary>„Gelesen“ bzw. „Schließen“.</summary>
    procedure DismissClick(Sender: TObject);
    /// <summary>Lassen sich die Versionen auf- und zuklappen (Ansicht „Alle Versionen“)?</summary>
    function Collapsible: Boolean;
  protected
    function BodyHeight: Integer; override;
  public
    /// <summary>Leerer Bereich; die Ansicht entscheidet und formatiert nach ARules.</summary>
    constructor Create(AOwner: TComponent; const ARules: IAtlasWelcomeStatusRules); reintroduce;
    destructor Destroy; override;
    procedure UpdateContent; override;
    /// <summary>Version auf- oder zuklappen (nur in „Alle Versionen“).</summary>
    procedure Toggle(const AVersion: string);
    /// <summary>Ist die Version AVersion aufgeklappt? Ohne Klappen immer.</summary>
    function IsExpanded(const AVersion: string): Boolean;
    /// <summary>„Neu in Atlas 1.1.0“ für eine Version, sonst „Neu in Atlas“.</summary>
    class function TitleFor(AView: TAtlasWhatsNewView; const AVersions: TAtlasWhatsNewVersions): string; static;
    /// <summary>Überschrift einer Version; in „Alle Versionen“ mit ▸/▾.</summary>
    class function HeadingText(const AVersion: string; ACollapsible, AExpanded: Boolean): string; static;
    /// <summary>Quelle der Neuigkeiten.</summary>
    property Source: IAtlasWhatsNewSource read FSource write SetSource;
    /// <summary>Kontextmenü der Karte.</summary>
    property Menu: TAtlasWhatsNewMenu read FMenu;
    /// <summary>Gezeigte Zeilen.</summary>
    property Rows: TArray<TAtlasWhatsNewRow> read FRows;
    /// <summary>Überschriften der Versionen.</summary>
    property Headings: TArray<TLabel> read FHeadings;
    /// <summary>Knopf „Gelesen“ bzw. „Schließen“.</summary>
    property DismissButton: TButton read FDismiss;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  Winapi.Windows,
  System.Math,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Welcome.Page.Hosting.Texts,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Schmaler bricht der Text eines Eintrags nicht um (logische Pixel bei 96 dpi).</summary>
  cMinEntryWidth = 120;

type
  /// <summary>Legt die Steuerelemente der Karte an: Überschriften, Zeilen mit Schalter und „Ausprobieren“, den
  /// Knopf zum Schließen. Schreibt in die Felder der Karte.</summary>
  TWhatsNewRowBuilder = record
  private
    FFrame: TAtlasWelcomeWhatsNewFrame;
  public
    constructor Create(AFrame: TAtlasWelcomeWhatsNewFrame);
    procedure AddHeading(const AVersion: string);
    procedure AddRows(const AVersion: TAtlasWhatsNewVersion);
    function NewRow(const AVersion: string; const AItem: TAtlasWhatsNewItem; ASection: TLabel): TAtlasWhatsNewRow;
    function NewSwitch(const ASetting: string): TCheckBox;
    procedure AddDismiss;
  end;

const
  /// <summary>Anfangsgröße der Liste lebender Karten: Die Willkommensseite zeigt eine, beim Neuaufbau kurz zwei.
  /// So wächst die Liste im Betrieb nicht.</summary>
  cLiveCapacity = 4;

var
  // Lebende Karten: Klicks auf Überschriften wirken über die Nachrichtenschleife, die Karte kann bis dahin frei
  // sein.
  Live: TList<TAtlasWelcomeWhatsNewFrame>;

{ TWhatsNewRowBuilder }

constructor TWhatsNewRowBuilder.Create(AFrame: TAtlasWelcomeWhatsNewFrame);
begin
  FFrame := AFrame;
end;

procedure TWhatsNewRowBuilder.AddHeading(const AVersion: string);
var
  mHeading: TLabel;
begin
  mHeading := FFrame.Add(TLabel.Create(nil));
  mHeading.Caption := FFrame.HeadingText(AVersion, FFrame.Collapsible, FFrame.IsExpanded(AVersion));
  mHeading.Font.Style := [fsBold];
  if FFrame.Collapsible then
  begin
    mHeading.Cursor := crHandPoint;
    mHeading.OnClick := FFrame.HeadingClick;
  end;
  mHeading.Tag := Length(FFrame.FHeadings);
  FFrame.FHeadings := FFrame.FHeadings + [mHeading];
  FFrame.FHeadingVersions := FFrame.FHeadingVersions + [AVersion];
end;

procedure TWhatsNewRowBuilder.AddRows(const AVersion: TAtlasWhatsNewVersion);
var
  mItem: TAtlasWhatsNewItem;
  mInExperimental: Boolean;
  mSection: TLabel;
  mRow: TAtlasWhatsNewRow;
begin
  mInExperimental := False;
  // Experimentelle Einträge nach den übrigen unter eigener Überschrift (#834).
  for mItem in FFrame.FRules.NewsOrdered(AVersion.Items) do
  begin
    mSection := nil;
    if mItem.Experimental and not mInExperimental then
    begin
      mInExperimental := True;
      mSection := FFrame.Add(TLabel.Create(nil));
      mSection.Caption := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeNewsExperimental);
      mSection.Font.Style := [fsItalic];
      TAtlasUiTheme.UseFontColor(mSection, clGrayText);
    end;
    // NewRow vergibt Length(FFrame.FRows) als Tag, darum erst danach anhängen.
    mRow := NewRow(AVersion.Version, mItem, mSection);
    FFrame.FRows := FFrame.FRows + [mRow];
  end;
end;

function TWhatsNewRowBuilder.NewRow(const AVersion: string; const AItem: TAtlasWhatsNewItem;
  ASection: TLabel): TAtlasWhatsNewRow;
var
  mKeyText: string;
begin
  Result := Default(TAtlasWhatsNewRow);
  Result.Section := ASection;
  Result.Version := AVersion;
  Result.Item := AItem;
  Result.Title := FFrame.Add(TLabel.Create(nil));
  // Englisch mit englischer IDE (#1458).
  Result.Title.Caption := FFrame.FRules.NewsTitle(AItem, TAtlasStrings.Language = TAtlasLanguage.English);
  Result.Title.Font.Style := [fsBold];
  mKeyText := '';
  if (FFrame.FSource <> nil) and (AItem.Key <> '') then
  begin
    mKeyText := FFrame.FSource.KeyText(AItem.Key);
  end;
  if mKeyText <> '' then
  begin
    Result.Key := FFrame.Add(TLabel.Create(nil));
    Result.Key.Caption := mKeyText;
    TAtlasUiTheme.UseFontColor(Result.Key, clGrayText);
  end;
  if AItem.Text <> '' then
  begin
    Result.Text := FFrame.Add(TAtlasWrapLabel.Create(nil));
    Result.Text.AutoSize := True;
    Result.Text.Caption := FFrame.FRules.NewsText(AItem, TAtlasStrings.Language = TAtlasLanguage.English);
  end;
  Result.Switch := NewSwitch(AItem.Setting);
  if (FFrame.FSource <> nil) and FFrame.FSource.CanTry(AItem) then
  begin
    Result.TryButton := FFrame.Add(TButton.Create(nil));
    Result.TryButton.Caption := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeNewsTry);
    Result.TryButton.Tag := Length(FFrame.FRows);
    Result.TryButton.OnClick := FFrame.TryClick;
  end;
end;

function TWhatsNewRowBuilder.NewSwitch(const ASetting: string): TCheckBox;
var
  mSwitch: TAtlasWhatsNewSwitch;
begin
  Result := nil;
  mSwitch := TAtlasWhatsNewSwitch.None;
  if (FFrame.FSource <> nil) and (ASetting <> '') then
  begin
    mSwitch := FFrame.FSource.SwitchOf(ASetting);
  end;
  if mSwitch = TAtlasWhatsNewSwitch.None then
  begin
    Exit;
  end;
  Result := FFrame.Add(TCheckBox.Create(nil));
  Result.Caption := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeNewsSwitch);
  Result.Checked := mSwitch = TAtlasWhatsNewSwitch.On;
  Result.Hint := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeNewsSwitchHint, [ASetting]);
  Result.ShowHint := True;
  Result.Tag := Length(FFrame.FRows);
  Result.OnClick := FFrame.SwitchClick;
end;

procedure TWhatsNewRowBuilder.AddDismiss;
begin
  if FFrame.FView = TAtlasWhatsNewView.Unread then
  begin
    FFrame.FDismiss := FFrame.Add(TButton.Create(nil));
    FFrame.FDismiss.Caption := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeNewsRead);
  end
  else if FFrame.FView <> TAtlasWhatsNewView.Hidden then
  begin
    FFrame.FDismiss := FFrame.Add(TButton.Create(nil));
    FFrame.FDismiss.Caption := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeNewsClose);
  end;
  if FFrame.FDismiss <> nil then
  begin
    FFrame.FDismiss.OnClick := FFrame.DismissClick;
  end;
end;

{ TAtlasWhatsNewMenu }

constructor TAtlasWhatsNewMenu.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FCurrentItem := TMenuItem.Create(Self);
  FCurrentItem.Caption := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeNewsShowCurrent);
  FCurrentItem.Tag := Ord(TAtlasWhatsNewView.Current);
  FCurrentItem.OnClick := ItemClick;
  Items.Add(FCurrentItem);
  FAllItem := TMenuItem.Create(Self);
  FAllItem.Caption := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeNewsShowAll);
  FAllItem.Tag := Ord(TAtlasWhatsNewView.All);
  FAllItem.OnClick := ItemClick;
  Items.Add(FAllItem);
end;

procedure TAtlasWhatsNewMenu.ItemClick(Sender: TObject);
var
  mView: TAtlasWhatsNewView;
  mSource: IAtlasWhatsNewSource;
begin
  mView := TAtlasWhatsNewView(TMenuItem(Sender).Tag);
  mSource := FSource;
  // Die Quelle baut Karte und Bereiche neu; das Menü darf nicht in seinem eigenen Klick verschwinden.
  if mSource <> nil then
  begin
    TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
      procedure
      begin
        mSource.Show(mView);
      end);
  end;
end;

{ TAtlasWelcomeWhatsNewFrame }

constructor TAtlasWelcomeWhatsNewFrame.Create(AOwner: TComponent; const ARules: IAtlasWelcomeStatusRules);
begin
  inherited Create(AOwner);
  FRules := ARules;
  FControls := TObjectList<TControl>.Create(True);
  FExpanded := TDictionary<string, Boolean>.Create;
  FScroll := TScrollBox.Create(Self);
  FScroll.Parent := Body;
  FScroll.Align := alClient;
  FScroll.BorderStyle := bsNone;
  FScroll.ParentBackground := True;
  FScroll.VertScrollBar.Tracking := True;
  FScroll.OnResize := ScrollResize;
  FMenu := TAtlasWhatsNewMenu.Create(Self);
  PopupMenu := FMenu;
  FView := TAtlasWhatsNewView.Hidden;
  Live.Add(Self);
end;

destructor TAtlasWelcomeWhatsNewFrame.Destroy;
begin
  Live.Remove(Self);
  if FMenu <> nil then
  begin
    FMenu.Source := nil;
  end;
  FreeAndNil(FControls);
  FreeAndNil(FExpanded);
  inherited;
end;

procedure TAtlasWelcomeWhatsNewFrame.SetSource(const AValue: IAtlasWhatsNewSource);
begin
  FSource := AValue;
  FMenu.Source := AValue;
  UpdateContent;
end;

function TAtlasWelcomeWhatsNewFrame.BodyHeight: Integer;
begin
  // Für die aktuelle Breite: Der Frame „Atlas“ setzt erst die Breite, dann die Höhe.
  Arrange;
  Result := FContentHeight;
  if Result < ScaleValue(cMinBodyHeight) then
  begin
    Result := ScaleValue(cMinBodyHeight);
  end;
end;

procedure TAtlasWelcomeWhatsNewFrame.UpdateContent;
var
  mView: TAtlasWhatsNewView;
begin
  // Ohne Fenster später: Die Tafel ruft UpdateContent nach dem Einhängen.
  if not HasWindow then
  begin
    Exit;
  end;
  mView := TAtlasWhatsNewView.Hidden;
  FVersions := nil;
  if FSource <> nil then
  begin
    mView := FSource.View;
    FVersions := FSource.Versions;
  end;
  // Beim Wechsel nach „Alle Versionen“ ist nur die neueste aufgeklappt.
  if (mView = TAtlasWhatsNewView.All) and (FView <> TAtlasWhatsNewView.All) then
  begin
    FExpanded.Clear;
    if Length(FVersions) > 0 then
    begin
      FExpanded.AddOrSetValue(FVersions[0].Version, True);
    end;
  end;
  FView := mView;
  Build;
  inherited;
end;

procedure TAtlasWelcomeWhatsNewFrame.Clear;
begin
  FRows := nil;
  FHeadings := nil;
  FHeadingVersions := nil;
  FDismiss := nil;
  FControls.Clear;
end;

function TAtlasWelcomeWhatsNewFrame.Add<T>(AControl: T): T;
begin
  Result := AControl;
  Result.Parent := FScroll;
  FControls.Add(Result);
end;

procedure TAtlasWelcomeWhatsNewFrame.Build;
var
  mVersion: TAtlasWhatsNewVersion;
  mHeaded: Boolean;
  mBuilder: TWhatsNewRowBuilder;
begin
  mBuilder := TWhatsNewRowBuilder.Create(Self);
  FUpdating := True;
  try
    Clear;
    // Überschriften je Version, sobald es mehr als eine gibt oder alle gezeigt werden.
    mHeaded := (Length(FVersions) > 1) or Collapsible;
    for mVersion in FVersions do
    begin
      if mHeaded then
      begin
        mBuilder.AddHeading(mVersion.Version);
      end;
      if IsExpanded(mVersion.Version) then
      begin
        mBuilder.AddRows(mVersion);
      end;
    end;
    mBuilder.AddDismiss;
  finally
    FUpdating := False;
  end;
  Arrange;
end;

procedure TAtlasWelcomeWhatsNewFrame.Arrange;
var
  mWidth, mTop, mGap, mButtonH, mIndex: Integer;
  mVersion: TAtlasWhatsNewVersion;
  mRow: TAtlasWhatsNewRow;

  procedure PlaceRow(const ARow: TAtlasWhatsNewRow);
  var
    mLeft, mRight, mBottom: Integer;
  begin
    mLeft := ScaleValue(cIndent);
    mRight := mWidth - ScaleValue(cIndent);
    if ARow.Section <> nil then
    begin
      ARow.Section.SetBounds(mLeft, mTop, ARow.Section.Width, ARow.Section.Height);
      Inc(mTop, ARow.Section.Height + mGap div 2);
    end;
    if ARow.TryButton <> nil then
    begin
      Dec(mRight, ScaleValue(cTryWidth));
      ARow.TryButton.SetBounds(mRight, mTop, ScaleValue(cTryWidth), mButtonH);
      Dec(mRight, mGap);
    end;
    if ARow.Switch <> nil then
    begin
      Dec(mRight, ScaleValue(cSwitchWidth));
      ARow.Switch.SetBounds(mRight, mTop + (mButtonH - ARow.Switch.Height) div 2, ScaleValue(cSwitchWidth),
        ARow.Switch.Height);
      Dec(mRight, mGap);
    end;
    ARow.Title.SetBounds(mLeft, mTop + (mButtonH - ARow.Title.Height) div 2, ARow.Title.Width, ARow.Title.Height);
    if ARow.Key <> nil then
    begin
      ARow.Key.SetBounds(mLeft + ARow.Title.Width + mGap, ARow.Title.Top, ARow.Key.Width, ARow.Key.Height);
    end;
    mBottom := mTop + mButtonH;
    if ARow.Text <> nil then
    begin
      // Breite zuerst: Das Label bricht danach um und passt seine Höhe an.
      ARow.Text.Width := Max(mRight - mLeft, ScaleValue(cMinEntryWidth));
      // AutoSize neu setzen: Erst das misst den umbrochenen Text für die neue Breite.
      ARow.Text.AutoSize := False;
      ARow.Text.AutoSize := True;
      ARow.Text.Left := mLeft;
      ARow.Text.Top := mBottom + ARow.Text.ScaleValue(2);
      mBottom := ARow.Text.Top + ARow.Text.Height;
    end;
    mTop := mBottom + mGap;
  end;

begin
  if FArranging or (FControls = nil) then
  begin
    Exit;
  end;
  FArranging := True;
  try
    mGap := ScaleValue(cRowGap);
    mButtonH := ScaleValue(cButtonHeight);
    // Breite des Frames statt der Scrollbox: Die richtet sich erst später nach dem Frame aus.
    mWidth := ClientWidth;
    if FScroll.VertScrollBar.IsScrollBarVisible then
    begin
      Dec(mWidth, GetSystemMetrics(SM_CXVSCROLL));
    end;
    mTop := mGap div 2 - FScroll.VertScrollBar.Position;
    for mVersion in FVersions do
    begin
      for mIndex := 0 to High(FHeadings) do
      begin
        if FHeadingVersions[mIndex] = mVersion.Version then
        begin
          FHeadings[mIndex].SetBounds(ScaleValue(cIndent), mTop, FHeadings[mIndex].Width, FHeadings[mIndex].Height);
          Inc(mTop, FHeadings[mIndex].Height + mGap div 2);
        end;
      end;
      for mRow in FRows do
      begin
        if mRow.Version = mVersion.Version then
        begin
          PlaceRow(mRow);
        end;
      end;
    end;
    if FDismiss <> nil then
    begin
      FDismiss.SetBounds(mWidth - ScaleValue(cIndent) - ScaleValue(cTryWidth), mTop, ScaleValue(cTryWidth), mButtonH);
      Inc(mTop, mButtonH + mGap div 2);
    end;
    FContentHeight := mTop + FScroll.VertScrollBar.Position;
  finally
    FArranging := False;
  end;
end;

procedure TAtlasWelcomeWhatsNewFrame.ScrollResize(Sender: TObject);
begin
  Arrange;
end;

procedure TAtlasWelcomeWhatsNewFrame.HeadingClick(Sender: TObject);
var
  mVersion: string;
  mFrame: TAtlasWelcomeWhatsNewFrame;
begin
  mVersion := FHeadingVersions[TLabel(Sender).Tag];
  mFrame := Self;
  // Nicht im Klick des Labels neu bauen: Toggle gibt es frei.
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
    procedure
    begin
      if Live.Contains(mFrame) then
      begin
        mFrame.Toggle(mVersion);
      end;
    end);
end;

procedure TAtlasWelcomeWhatsNewFrame.SwitchClick(Sender: TObject);
var
  mSource: IAtlasWhatsNewSource;
  mSetting: string;
  mValue: Boolean;
begin
  if FUpdating or (FSource = nil) then
  begin
    Exit;
  end;
  mSource := FSource;
  mSetting := FRows[TCheckBox(Sender).Tag].Item.Setting;
  mValue := TCheckBox(Sender).Checked;
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
    procedure
    begin
      mSource.SetSwitch(mSetting, mValue);
    end);
end;

procedure TAtlasWelcomeWhatsNewFrame.TryClick(Sender: TObject);
var
  mSource: IAtlasWhatsNewSource;
  mItem: TAtlasWhatsNewItem;
begin
  if FSource = nil then
  begin
    Exit;
  end;
  mSource := FSource;
  mItem := FRows[TButton(Sender).Tag].Item;
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
    procedure
    begin
      mSource.TryItem(mItem);
    end);
end;

procedure TAtlasWelcomeWhatsNewFrame.DismissClick(Sender: TObject);
var
  mSource: IAtlasWhatsNewSource;
begin
  if FSource = nil then
  begin
    Exit;
  end;
  mSource := FSource;
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
    procedure
    begin
      mSource.Dismiss;
    end);
end;

function TAtlasWelcomeWhatsNewFrame.Collapsible: Boolean;
begin
  Result := FView = TAtlasWhatsNewView.All;
end;

procedure TAtlasWelcomeWhatsNewFrame.Toggle(const AVersion: string);
begin
  if not Collapsible then
  begin
    Exit;
  end;
  FExpanded.AddOrSetValue(AVersion, not IsExpanded(AVersion));
  Build;
  HeightChanged;
end;

function TAtlasWelcomeWhatsNewFrame.IsExpanded(const AVersion: string): Boolean;
begin
  if not Collapsible then
  begin
    Exit(True);
  end;
  if not FExpanded.TryGetValue(AVersion, Result) then
  begin
    Result := False;
  end;
end;

class function TAtlasWelcomeWhatsNewFrame.TitleFor(AView: TAtlasWhatsNewView;
  const AVersions: TAtlasWhatsNewVersions): string;
begin
  if (AView <> TAtlasWhatsNewView.All) and (Length(AVersions) = 1) then
  begin
    Result := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeNewsTitle, [AVersions[0].Version]);
  end
  else
  begin
    Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeNewsTitlePlain);
  end;
end;

class function TAtlasWelcomeWhatsNewFrame.HeadingText(const AVersion: string; ACollapsible,
  AExpanded: Boolean): string;
begin
  Result := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeNewsVersion, [AVersion]);
  if not ACollapsible then
  begin
    Exit;
  end;
  if AExpanded then
  begin
    Result := #$25BE' ' + Result;
  end
  else
  begin
    Result := #$25B8' ' + Result;
  end;
end;

initialization
  Live := TList<TAtlasWelcomeWhatsNewFrame>.Create;
  Live.Capacity := cLiveCapacity;

finalization
  FreeAndNil(Live);

end.
