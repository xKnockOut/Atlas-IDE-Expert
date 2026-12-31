/// <summary>Karte „Neu in Atlas“ in der IDE: Quelle der Karte und Bereich atlas.news.</summary>
/// <remarks>
/// Karte „Neu in Atlas“ in der IDE (#756): Quelle der Karte
/// (IAtlasWhatsNewSource) und Bereich atlas.news der Willkommensseite.
/// - whatsnew.json liegt neben den BPLs oder eine Ebene darüber (Release-Paket:
///   &lt;Ziel&gt;\Win32\…bpl, &lt;Ziel&gt;\whatsnew.json); Beispieldateien relativ dazu.
/// - Gesehene Version: WhatsNewSeen in den Plugin-Einstellungen (Registry).
///   Beim ersten Start wird die aktuelle Version gemerkt, es gibt dann nichts
///   Ungelesenes. „Gelesen“ merkt die aktuelle Version.
/// - welcomePage.whatsNew: off zeigt nichts (auch kein Kontextmenü), afterUpdate
///   zeigt nach einem Versionswechsel die übersprungenen Versionen, always
///   zusätzlich danach die Neuerungen der aktuellen Version.
/// - „Neuigkeiten dieser Version zeigen“ und „Alle Versionen“ (Kontextmenü,
///   Befehlspalette) gelten bis „Schließen“ oder zum Neustart.
/// - Der Schalter einer Zeile setzt die Einstellung über die gespeicherten
///   Werte (wie die Optionsseite, #227), das Tastenkürzel kommt aus der
///   Tasten-Einstellung der Zeile.</remarks>
unit Atlas.IDE.Welcome.Adapters.WhatsNew;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.News,
  Atlas.IDE.Welcome.Page.Contract.Access;

type
  /// <summary>Titel der Karte zur Ansicht AView mit den Versionen AVersions.</summary>
  TAtlasWhatsNewTitle = reference to function(AView: TAtlasWhatsNewView;
    const AVersions: TAtlasWhatsNewVersions): string;

  TAtlasIdeWhatsNew = class(TInterfacedObject, IAtlasWhatsNewSource)
  public const
    /// <summary>Reihenfolge außerhalb des Atlas-Layouts; nach einem Update ganz vorn.</summary>
    cOrder = 50;
  private
    // Regeln, Bereiche und Einstellungen; reicht die Shell herein.
    FPage: TAtlasPageAccess;
    FTitleText: TAtlasWhatsNewTitle;
    FVersions: TAtlasWhatsNewVersions;
    FFolder: string;
    FSeen: string;
    FCurrent: string;
    FManual: Boolean;
    FManualView: TAtlasWhatsNewView;
    FTitle: string;
    FOrderShown: Integer;
    FCommandExists: TFunc<string, Boolean>;
    FRun: TProc<string>;
    FMessage: TAtlasMessageSink;
    /// <summary>Liest die Karte neu und lässt Auswahl und Inhalt neu zeichnen.</summary>
    procedure Changed;
    /// <summary>Modus aus der Einstellung welcomePage.whatsNew.</summary>
    function Mode: TAtlasWhatsNewMode;
  public
    /// <summary>APage: Regeln, Bereiche und Einstellungen; ACommandExists/ARun: Atlas-Befehle der Palette;
    /// AMessage: Zeile in die Meldungsansicht; ATitleText: Titel der Karte.</summary>
    constructor Create(const APage: TAtlasPageAccess; const ACommandExists: TFunc<string, Boolean>;
      const ARun, AMessage: TProc<string>; const ATitleText: TAtlasWhatsNewTitle);
    /// <summary>whatsnew.json lesen und den Bereich anmelden.</summary>
    procedure Start;
    /// <summary>Bereich und Fabrik abmelden (beim Entladen).</summary>
    procedure Stop;
    /// <summary>Titel und Reihenfolge des Bereichs nachführen (nach jeder Änderung der Einstellungen).</summary>
    procedure Refresh;
    /// <summary>Einträge an die laufende Version anhängen (#767: neue Bereiche im eigenen Layout); doppelte
    /// Titel fallen weg.</summary>
    procedure Announce(const AItems: TArray<TAtlasWhatsNewItem>);
    /// <summary>Steht die Karte oben (Ungelesenes nach einem Update)?</summary>
    function OnTop: Boolean;
    /// <summary>Kontextmenü und Befehle: nur, wenn welcomePage.whatsNew nicht off ist.</summary>
    function Active: Boolean;
    /// <summary>Anmeldung der Karte mit Titel, Spalte und Schalter; nach einem Update oben.</summary>
    function Section: TAtlasWelcomeSection;
    { IAtlasWhatsNewSource }
    /// <inheritdoc/>
    function View: TAtlasWhatsNewView;
    /// <inheritdoc/>
    function Versions: TAtlasWhatsNewVersions;
    /// <inheritdoc/>
    function SwitchOf(const ASetting: string): TAtlasWhatsNewSwitch;
    /// <inheritdoc/>
    function KeyText(const AKey: string): string;
    /// <inheritdoc/>
    function CanTry(const AItem: TAtlasWhatsNewItem): Boolean;
    /// <inheritdoc/>
    procedure SetSwitch(const ASetting: string; AOn: Boolean);
    /// <inheritdoc/>
    procedure TryItem(const AItem: TAtlasWhatsNewItem);
    /// <inheritdoc/>
    procedure Dismiss;
    /// <inheritdoc/>
    procedure Show(AView: TAtlasWhatsNewView);
    /// <summary>Ordner mit whatsnew.json: neben dem Plugin oder eine Ebene darüber; '' ohne Datei.</summary>
    class function FindFolder(const APluginDir: string): string; static;
    /// <summary>Beispieldatei ASample relativ zu AFolder; '' bei absolutem Pfad oder „..“.</summary>
    class function SamplePath(const AFolder, ASample: string): string; static;
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.Diagnostics.MainThread,
  Vcl.Menus,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Product.Version,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.History,
  Atlas.Plugin.Settings.QuickToggles,
  Atlas.IDE.Welcome.Core.Texts,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Results.Commands,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Foundation.Settings;

{ TAtlasIdeWhatsNew }

constructor TAtlasIdeWhatsNew.Create(const APage: TAtlasPageAccess; const ACommandExists: TFunc<string, Boolean>;
  const ARun, AMessage: TProc<string>; const ATitleText: TAtlasWhatsNewTitle);
begin
  inherited Create;
  FPage := APage;
  FTitleText := ATitleText;
  FCommandExists := ACommandExists;
  FRun := ARun;
  FMessage := TAtlasMessageSink.Create(AMessage);
  FCurrent := TAtlasPluginVersion.cVersion;
  FManualView := TAtlasWhatsNewView.Hidden;
  FOrderShown := -1;
end;

procedure TAtlasIdeWhatsNew.Changed;
begin
  Refresh;
  // Auswahl (sichtbar, oben) und Inhalt der Karte.
  FPage.Sections.Changed;
  FPage.Sections.Changed(TAtlasWelcomeIds.cNews);
end;

function TAtlasIdeWhatsNew.Mode: TAtlasWhatsNewMode;
begin
  Result := FPage.News.ModeOf(FPage.Settings.Current().WelcomePageWhatsNew);
end;

procedure TAtlasIdeWhatsNew.Start;
var
  mStored: TAtlasWelcomeValues;
  mCurrent, mJson: string;
begin
  FFolder := FindFolder(TAtlasIdeHost.InstallFolder);
  FVersions := nil;
  if (FFolder <> '') and TAtlasDataFile.TryRead(FFolder + cAtlasWhatsNewFile, mJson) then
  begin
    FVersions := FPage.News.Parse(mJson);
  end;
  mStored := FPage.Settings.Stored();
  FSeen := mStored.WhatsNewSeen;
  if FPage.News.SeenAfterStart(FSeen, FCurrent) <> FSeen then
  begin
    // Erste Installation: nichts Ungelesenes. Gespeichert wird nach dem Laden des Plugins.
    FSeen := FPage.News.SeenAfterStart(FSeen, FCurrent);
    mCurrent := FCurrent;
    TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
      procedure
      var
        mNext: TAtlasWelcomeValues;
      begin
        mNext := FPage.Settings.Stored();
        if mNext.WhatsNewSeen <> '' then
        begin
          Exit;
        end;
        mNext.WhatsNewSeen := mCurrent;
        FPage.Settings.Update(mNext);
      end);
  end;
  Refresh;
end;

procedure TAtlasIdeWhatsNew.Stop;
begin
  FPage.Sections.Remove(TAtlasWelcomeIds.cNews);
end;

procedure TAtlasIdeWhatsNew.Refresh;
var
  mNext: TAtlasWelcomeSection;
begin
  mNext := Section;
  // Nur bei Änderung neu anmelden: Add meldet allen Beobachtern, und die rufen wieder Refresh.
  if (mNext.Title = FTitle) and (mNext.Order = FOrderShown) then
  begin
    Exit;
  end;
  FTitle := mNext.Title;
  FOrderShown := mNext.Order;
  FPage.Sections.Add(mNext);
end;

procedure TAtlasIdeWhatsNew.Announce(const AItems: TArray<TAtlasWhatsNewItem>);
begin
  if Length(AItems) = 0 then
  begin
    Exit;
  end;
  FVersions := FPage.News.WithItems(FVersions, FCurrent, AItems);
  Changed;
end;

function TAtlasIdeWhatsNew.OnTop: Boolean;
begin
  Result := View = TAtlasWhatsNewView.Unread;
end;

function TAtlasIdeWhatsNew.Active: Boolean;
begin
  Result := Mode <> TAtlasWhatsNewMode.Off;
end;

function TAtlasIdeWhatsNew.Section: TAtlasWelcomeSection;
var
  mPosition: Integer;
begin
  mPosition := cOrder;
  if OnTop then
  begin
    mPosition := 0;
  end;
  Result := TAtlasWelcomeSection.Create(TAtlasWelcomeIds.cNews,
    FTitleText(View, Versions), mPosition, TAtlasWelcomeColumn.Right,
    function: Boolean
    begin
      Result := View <> TAtlasWhatsNewView.Hidden;
    end);
end;

function TAtlasIdeWhatsNew.View: TAtlasWhatsNewView;
begin
  if not Active then
  begin
    Exit(TAtlasWhatsNewView.Hidden);
  end;
  if FManual then
  begin
    Exit(FManualView);
  end;
  Result := FPage.News.ViewFor(Mode, FVersions, FSeen, FCurrent);
end;

function TAtlasIdeWhatsNew.Versions: TAtlasWhatsNewVersions;
begin
  Result := FPage.News.VersionsFor(View, FVersions, FSeen, FCurrent);
end;

function TAtlasIdeWhatsNew.SwitchOf(const ASetting: string): TAtlasWhatsNewSwitch;
var
  mValue: Boolean;
begin
  // Gespeicherte Werte wie die Optionsseite: Der Schalter ändert genau diese.
  Result := TAtlasWhatsNewSwitch.None;
  if not TAtlasQuickToggles.GetFlag(TAtlasSettings.Stored, ASetting, mValue) then
  begin
    Exit;
  end;
  if mValue then
  begin
    Result := TAtlasWhatsNewSwitch.On;
  end
  else
  begin
    Result := TAtlasWhatsNewSwitch.Off;
  end;
end;

function TAtlasIdeWhatsNew.KeyText(const AKey: string): string;
var
  mStore: IAtlasMemorySettingsStore;
begin
  Result := '';
  mStore := TAtlasMemorySettingsStore.FromSettings(TAtlasSettings.Current);
  if mStore.HasInteger(AKey) and (mStore.ReadInteger(AKey, 0) > 0) then
  begin
    Result := ShortCutToText(TShortCut(mStore.ReadInteger(AKey, 0)));
  end;
end;

function TAtlasIdeWhatsNew.CanTry(const AItem: TAtlasWhatsNewItem): Boolean;
begin
  if AItem.Command <> '' then
  begin
    Exit(Assigned(FCommandExists) and FCommandExists(AItem.Command));
  end;
  Result := (SamplePath(FFolder, AItem.Sample) <> '') and FileExists(SamplePath(FFolder, AItem.Sample));
end;

procedure TAtlasIdeWhatsNew.SetSwitch(const ASetting: string; AOn: Boolean);
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      Next: TAtlasPluginSettings;
    begin
      Next := TAtlasSettings.Stored;
      if not TAtlasQuickToggles.SetFlag(Next, ASetting, AOn) then
      begin
        Exit;
      end;
      // Update meldet OnChanged: Die Funktion wirkt sofort, die Optionsseite zeigt denselben Wert.
      TAtlasSettings.Update(Next);
      FPage.Sections.Changed(TAtlasWelcomeIds.cNews);
    end);
end;

procedure TAtlasIdeWhatsNew.TryItem(const AItem: TAtlasWhatsNewItem);
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      FileName: string;
      Line: Integer;
    begin
      if AItem.Command <> '' then
      begin
        if Assigned(FCommandExists) and FCommandExists(AItem.Command) and Assigned(FRun) then
        begin
          FRun(AItem.Command);
        end
        else
        begin
          FMessage.Say(TAtlasWelcomeHostStrings.Fmt(TAtlasWelcomeHostTextId.WelcomeNewsNoCommand, [AItem.Command]));
        end;
        Exit;
      end;
      FileName := SamplePath(FFolder, AItem.Sample);
      if (FileName = '') or not FileExists(FileName) then
      begin
        FMessage.Say(TAtlasWelcomeHostStrings.Fmt(TAtlasWelcomeHostTextId.WelcomeNewsNoSample, [AItem.Sample]));
        Exit;
      end;
      // whatsnew.json zählt Zeilen ab 1, der Editor ab 0.
      Line := AItem.Line - 1;
      if Line < 0 then
      begin
        Line := 0;
      end;
      TAtlasIdeResults.Open(FileName, Line, 0);
    end);
end;

procedure TAtlasIdeWhatsNew.Dismiss;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      mNext: TAtlasWelcomeValues;
    begin
      if View = TAtlasWhatsNewView.Unread then
      begin
        // „Gelesen“: Die aktuelle Version gilt als gesehen, auch nach einem Neustart.
        FSeen := FCurrent;
        FManual := False;
        mNext := FPage.Settings.Stored();
        mNext.WhatsNewSeen := FCurrent;
        FPage.Settings.Update(mNext);
      end
      else
      begin
        // „Schließen“: bis zum nächsten Start ausgeblendet.
        FManual := True;
        FManualView := TAtlasWhatsNewView.Hidden;
      end;
      Changed;
    end);
end;

procedure TAtlasIdeWhatsNew.Show(AView: TAtlasWhatsNewView);
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      if not Active then
      begin
        Exit;
      end;
      if Length(FPage.News.VersionsFor(AView, FVersions, FSeen, FCurrent)) = 0 then
      begin
        FMessage.Say(TAtlasWelcomeHostStrings.Fmt(TAtlasWelcomeHostTextId.WelcomeNewsMissing,
          [cAtlasWhatsNewFile]));
        Exit;
      end;
      FManual := True;
      FManualView := AView;
      Changed;
    end);
end;

class function TAtlasIdeWhatsNew.FindFolder(const APluginDir: string): string;
var
  mCandidate: string;
begin
  Result := '';
  if APluginDir = '' then
  begin
    Exit;
  end;
  mCandidate := IncludeTrailingPathDelimiter(APluginDir);
  if FileExists(mCandidate + cAtlasWhatsNewFile) then
  begin
    Exit(mCandidate);
  end;
  mCandidate := IncludeTrailingPathDelimiter(ExpandFileName(mCandidate + '..'));
  if FileExists(mCandidate + cAtlasWhatsNewFile) then
  begin
    Result := mCandidate;
  end;
end;

class function TAtlasIdeWhatsNew.SamplePath(const AFolder, ASample: string): string;
begin
  Result := '';
  // Nur Dateien im Installationsordner: whatsnew.json ist Teil der Installation, aber kein Ort für fremde Pfade.
  if (AFolder = '') or (ASample = '') or (Pos('..', ASample) > 0) or (Pos(':', ASample) > 0) or
    CharInSet(ASample[1], ['\', '/']) then
  begin
    Exit;
  end;
  Result := IncludeTrailingPathDelimiter(AFolder) + StringReplace(ASample, '/', PathDelim, [rfReplaceAll]);
end;

end.
