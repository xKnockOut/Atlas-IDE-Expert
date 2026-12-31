/// <summary>Karte „Atlas entdecken“ in der IDE: Quelle der Karte und Bereich atlas.discover.</summary>
/// <remarks>
/// Karte „Atlas entdecken“ in der IDE (#757): Quelle der Karte
/// (IAtlasDiscoverSource) und Bereich atlas.discover der Willkommensseite.
/// - Tipps aus tips.json im Installationsordner, Zählung und Zustand aus der
///   gemeinsamen Zählung TAtlasIdeCommandUsage (#600): usage.json und der
///   Abschnitt "discover" von shortcut-tips.json (gesperrte Tipps, zuletzt
///   gezeigter).
/// - Je IDE-Start legt die erste Anfrage die Reihenfolge fest
///   (TAtlasDiscover.Order): noch nie benutzte zuerst, dann die am längsten
///   nicht benutzten; mit tips.usageTracking aus der Reihe nach. Der zuletzt
///   gezeigte Tipp wird gemerkt, der nächste Start beginnt danach.
/// - Eingeschaltet heißt: Einstellung des Tipps an (Registry-Name wie bei den
///   Schnellschaltern, #227; eine Auswahl wie WelcomePageWhatsNew gilt außer
///   bei „off“ als an) und Befehl in der Befehlspalette sichtbar (#502 koppelt
///   die Befehle an ihre Einstellungen). Atlas-Tasten ohne Befehl der Palette
///   (Befehlspalette, Vervollständigung, Parameter-Hint) gelten als Befehl mit
///   der Taste aus den Einstellungen. Abgeschaltete Funktionen kommen nie, auch
///   nicht nach „Nächster Tipp“.
/// - „Ausprobieren“: Beispieldatei an der Stelle aus tips.json öffnen (mit
///   Hinweis auf das Kürzel in der Meldungsansicht), sonst den Befehl aus
///   "try" bzw. "command" über die Befehlspalette ausführen (zählt dann als
///   Aufruf); der Tipp zur Befehlspalette öffnet sie.
/// - „Nicht mehr zeigen“ sperrt den Tipp dauerhaft und speichert sofort.
/// - welcomePage.discover aus: kein Bereich, keine Auswahl.
/// Protokoll anonym: nur Zahlen, keine Befehle, keine Pfade.</remarks>
unit Atlas.IDE.Welcome.Shell.Discover;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Commands.Tips,
  Atlas.IDE.Welcome.Core.TipQueue,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Page.Contract;

type
  TAtlasIdeDiscover = class(TInterfacedObject, IAtlasDiscoverSource)
  public const
    /// <summary>Reihenfolge außerhalb des Atlas-Layouts (dort Spalte 2 unter „Neu in Atlas“).</summary>
    cOrder = 60;
  private class var
    FInstance: TAtlasIdeDiscover;
  private
    FCommands: TFunc<TArray<TAtlasCommand>>;
    FRun: TProc<string>;
    FMessage: TAtlasMessageSink;
    FQueued: Boolean;
    FQueue: TArray<string>;
    FState: TAtlasDiscoverState;
    FCurrent: string;
    FTitle: string;
    FStarted: Boolean;
    // Befehlsliste für einen Durchgang über alle Tipps (AllowedIds): einmal gebaut statt je Tipp, damit der Start
    // nicht bremst.
    FSnapshot: TArray<TAtlasCommand>;
    FSnapshotActive: Boolean;
    /// <summary>Befehle der Palette; während AllowedIds die einmal gebaute Liste.</summary>
    function Commands: TArray<TAtlasCommand>;
    /// <summary>„Ausprobieren“ für ATip: Beispiel öffnen, sonst den Befehl über die Palette ausführen.</summary>
    procedure TryFound(const ATip: TAtlasTip);
    /// <summary>Lässt Sichtbarkeit und Inhalt der Karte neu bestimmen.</summary>
    procedure Changed;
    /// <summary>Alle Tipps aus tips.json; leer ohne Zählung.</summary>
    function Tips: TAtlasTips;
    /// <summary>Nutzungszählung an und verfügbar?</summary>
    function Tracking: Boolean;
    /// <summary>Befehl AId der Palette oder Atlas-Taste aus den Einstellungen; False ohne.</summary>
    function FindCommand(const AId: string; out ACommand: TAtlasCommand): Boolean;
    /// <summary>„Ausprobieren“ kann AId ausführen: Befehl der Palette oder die Befehlspalette selbst.</summary>
    function CanRun(const AId: string): Boolean;
    /// <summary>Ist die Funktion des Tipps ATip eingeschaltet und ihr Befehl vorhanden?</summary>
    function IsEnabled(const ATip: TAtlasTip): Boolean;
    /// <summary>Kennungen der Tipps, die gerade in Frage kommen (eingeschaltet, nicht gesperrt).</summary>
    function AllowedIds: TArray<string>;
    /// <summary>Legt beim ersten Bedarf je IDE-Start die Reihenfolge der Tipps fest.</summary>
    procedure EnsureQueue;
    /// <summary>Liest gesperrte und zuletzt gezeigte Tipps aus der Zählung.</summary>
    procedure LoadState;
    /// <summary>Zustand in shortcut-tips.json; ANow = sofort speichern.</summary>
    procedure StoreState(ANow: Boolean);
    /// <summary>Den zu zeigenden Tipp bestimmen und als zuletzt gezeigt merken; '' ohne.</summary>
    function Current: string;
    /// <summary>Pfad der Beispieldatei des Tipps ATip; leer, wenn es sie nicht gibt.</summary>
    function SamplePath(const ATip: TAtlasTip): string;
  public
    /// <summary>ACommands: sichtbare Atlas-Befehle der Palette mit Taste; ARun: Befehl ausführen;
    /// AMessage: Zeile in die Meldungsansicht.</summary>
    constructor Create(const ACommands: TFunc<TArray<TAtlasCommand>>; const ARun: TProc<string>;
      const AMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Bereich und Fabrik anmelden.</summary>
    procedure Start;
    /// <summary>Bereich und Fabrik abmelden (beim Entladen).</summary>
    procedure Stop;
    /// <summary>Nach geänderten Einstellungen: Auswahl und Karte neu (die Reihenfolge des Starts bleibt).</summary>
    procedure Refresh;
    /// <summary>Anmeldung des Bereichs „Atlas entdecken“ mit Titel, Spalte und Schalter.</summary>
    function Section: TAtlasWelcomeSection;
    /// <summary>Gibt es gerade einen Tipp (welcomePage.discover an, eingeschaltete Funktion, nicht gesperrt)?
    /// </summary>
    function Active: Boolean;
    /// <summary>„Gesperrte Tipps wieder zeigen“ (Einstellungen): Sperren aufheben und sofort speichern; ohne
    /// gemeinsame Zählung direkt in der Datei.</summary>
    class procedure UnblockAll; static;
    /// <summary>„Ausprobieren“ über die Dienste von Base (#1455): Befehl AId ausführen, beim Tipp zur
    /// Befehlspalette diese öffnen.</summary>
    class procedure TryCommand(AId: string); static;
    { IAtlasDiscoverSource }
    /// <inheritdoc/>
    function Card(out ACard: TAtlasDiscoverCard): Boolean;
    /// <inheritdoc/>
    procedure TryTip(const AId: string);
    /// <inheritdoc/>
    procedure NextTip(const AId: string);
    /// <inheritdoc/>
    procedure BlockTip(const AId: string);
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Commands.Usage,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Commands.ShortcutTips,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Welcome.Shell.Texts,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Commands.Hosting.Usage,
  Atlas.IDE.Base.Commands.Hosting.ShortcutTips,
  Atlas.ToolsApi.Results.Commands,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Welcome.Page.Hosting.Discover,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Shell.PageAccess;

function English: Boolean;
begin
  Result := TAtlasStrings.Language = TAtlasLanguage.English;
end;

{ TAtlasIdeDiscover }

constructor TAtlasIdeDiscover.Create(const ACommands: TFunc<TArray<TAtlasCommand>>; const ARun: TProc<string>;
  const AMessage: TProc<string>);
begin
  inherited Create;
  FCommands := ACommands;
  FRun := ARun;
  FMessage := TAtlasMessageSink.Create(AMessage);
  FInstance := Self;
end;

destructor TAtlasIdeDiscover.Destroy;
begin
  if FInstance = Self then
  begin
    FInstance := nil;
  end;
  inherited;
end;

function TAtlasIdeDiscover.Commands: TArray<TAtlasCommand>;
begin
  Result := nil;
  if FSnapshotActive then
  begin
    Result := FSnapshot;
  end
  else if Assigned(FCommands) then
  begin
    Result := FCommands();
  end;
end;

procedure TAtlasIdeDiscover.TryFound(const ATip: TAtlasTip);
var
  mFileName: string;
  mCommand: TAtlasCommand;
  mRunnable: Boolean;
begin
  mFileName := SamplePath(ATip);
  // Den Befehl nur nachschlagen, wenn es kein Beispiel gibt.
  mRunnable := (mFileName = '') and (ATip.Sample = '') and CanRun(ATip.TryId) and Assigned(FRun);
  case TAtlasDiscoverSteps.TryOf(mFileName <> '', ATip.Sample, mRunnable) of
    TAtlasDiscoverTry.OpenSample:
      begin
        // tips.json zählt Zeilen und Spalten ab 1, der Editor ab 0.
        TAtlasIdeResults.Open(mFileName, TAtlasDiscoverSteps.EditorIndex(ATip.Line),
          TAtlasDiscoverSteps.EditorIndex(ATip.Column));
        if (ATip.Command <> '') and FindCommand(ATip.Command, mCommand) and (mCommand.ShortCut <> '') then
        begin
          FMessage.Say(TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeDiscoverPressKey,
            [mCommand.ShortCut]));
        end;
      end;
    TAtlasDiscoverTry.NoSample:
      FMessage.Say(TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeDiscoverNoSample, [ATip.Sample]));
    TAtlasDiscoverTry.RunCommand:
      // Über die Palette: zählt als Aufruf (#600) und steht im Verlauf.
      FRun(ATip.TryId);
    TAtlasDiscoverTry.NoCommand:
      FMessage.Say(TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeDiscoverNoCommand, [ATip.TryId]));
  end;
end;

procedure TAtlasIdeDiscover.Changed;
begin
  // Sichtbarkeit (letzter Tipp gesperrt) und Inhalt der Karte.
  TAtlasWelcomeSections.Default.Changed;
  TAtlasWelcomeSections.Default.Changed(TAtlasWelcomeIds.cDiscover);
end;

function TAtlasIdeDiscover.Tips: TAtlasTips;
begin
  Result := nil;
  if TAtlasIdeCommandUsage.Instance <> nil then
  begin
    Result := TAtlasIdeCommandUsage.Instance.Tips;
  end;
end;

function TAtlasIdeDiscover.Tracking: Boolean;
begin
  Result := TAtlasSettings.Current.TipsUsageTracking and (TAtlasIdeCommandUsage.Instance <> nil);
end;

function TAtlasIdeDiscover.FindCommand(const AId: string; out ACommand: TAtlasCommand): Boolean;
var
  mCommand: TAtlasCommand;
  mKeyText: string;
begin
  ACommand := Default(TAtlasCommand);
  for mCommand in Commands do
  begin
    if SameText(mCommand.Id, AId) then
    begin
      ACommand := mCommand;
      Exit(True);
    end;
  end;
  // Atlas-Taste ohne Befehl der Palette: Taste aus den Einstellungen, nicht über die Palette ausführbar.
  Result := TAtlasIdeShortcutTips.KeyOnlyText(AId, mKeyText);
  if Result then
  begin
    ACommand.Id := AId;
    ACommand.ShortCut := mKeyText;
  end;
end;

function TAtlasIdeDiscover.CanRun(const AId: string): Boolean;
var
  mCommand: TAtlasCommand;
begin
  Result := (AId <> '') and FindCommand(AId, mCommand);
  Result := TAtlasDiscoverSteps.Runnable(AId, Result, mCommand.IsAtlas,
    SameText(AId, TAtlasShortcutTips.cPaletteCommandId));
end;

function TAtlasIdeDiscover.IsEnabled(const ATip: TAtlasTip): Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := TAtlasDiscover.IsEnabled(ATip,
    function(AName: string): Boolean
    begin
      // Unbekannter Name: lieber kein Tipp als einer zu einer Funktion, die es so nicht gibt.
      Result := TAtlasDiscover.SettingOn(mSettings, AName);
    end,
    function(AId: string): Boolean
    var
      Command: TAtlasCommand;
    begin
      Result := FindCommand(AId, Command);
    end);
end;

function TAtlasIdeDiscover.AllowedIds: TArray<string>;
var
  mTip: TAtlasTip;
  mOuter: Boolean;
begin
  Result := nil;
  mOuter := not FSnapshotActive;
  if mOuter then
  begin
    FSnapshot := Commands;
    FSnapshotActive := True;
  end;
  try
    for mTip in Tips do
    begin
      if not FState.IsBlocked(mTip.Id) and IsEnabled(mTip) then
      begin
        Result := Result + [mTip.Id];
      end;
    end;
  finally
    if mOuter then
    begin
      FSnapshotActive := False;
      FSnapshot := nil;
    end;
  end;
end;

procedure TAtlasIdeDiscover.EnsureQueue;
var
  mUsage: TAtlasCommandUsage;
begin
  if FQueued then
  begin
    Exit;
  end;
  FQueued := True;
  LoadState;
  mUsage := nil;
  if TAtlasIdeCommandUsage.Instance <> nil then
  begin
    mUsage := TAtlasIdeCommandUsage.Instance.Usage;
  end;
  FQueue := TAtlasDiscover.Order(Tips, mUsage, FState,
    function(ATip: TAtlasTip): Boolean
    begin
      Result := IsEnabled(ATip);
    end, Tracking);
  // Anonym: nur Zahlen.
  TAtlasGuard.Log(Format('Atlas entdecken (#757): %d von %d Tipps in Frage', [Length(FQueue), Length(Tips)]));
end;

procedure TAtlasIdeDiscover.LoadState;
begin
  FState := Default(TAtlasDiscoverState);
  if TAtlasIdeCommandUsage.Instance <> nil then
  begin
    FState := TAtlasDiscoverState.Parse(TAtlasIdeCommandUsage.Instance.Usage.Section(TAtlasDiscover.cSectionName));
  end;
end;

procedure TAtlasIdeDiscover.StoreState(ANow: Boolean);
var
  mHolder: TAtlasIdeCommandUsage;
begin
  mHolder := TAtlasIdeCommandUsage.Instance;
  if mHolder = nil then
  begin
    Exit;
  end;
  if mHolder.Usage.Section(TAtlasDiscover.cSectionName) = FState.ToJson then
  begin
    Exit;
  end;
  mHolder.Usage.SetSection(TAtlasDiscover.cSectionName, FState.ToJson);
  if ANow then
  begin
    mHolder.SaveNow;
  end
  else
  begin
    mHolder.Changed;
  end;
end;

function TAtlasIdeDiscover.Current: string;
begin
  Result := '';
  if not TAtlasSettings.Current.WelcomePageDiscover then
  begin
    Exit;
  end;
  EnsureQueue;
  FCurrent := TAtlasDiscover.Pick(FQueue, AllowedIds, FCurrent);
  Result := FCurrent;
  if (Result <> '') and not SameText(FState.Last, Result) then
  begin
    // Der nächste Start beginnt nach diesem Tipp.
    FState.Last := Result;
    StoreState(False);
  end;
end;

function TAtlasIdeDiscover.SamplePath(const ATip: TAtlasTip): string;
begin
  Result := '';
  if TAtlasIdeCommandUsage.Instance <> nil then
  begin
    Result := TAtlasTipCatalog.FileIn(TAtlasIdeCommandUsage.Instance.Folder, ATip.Sample);
  end;
  if (Result <> '') and not FileExists(Result) then
  begin
    Result := '';
  end;
end;

procedure TAtlasIdeDiscover.Start;
begin
  FStarted := True;
  TAtlasWelcomeViews.Register(TAtlasWelcomeIds.cDiscover,
    function(AOwner: TComponent): TAtlasWelcomeSectionFrame
    var
      Frame: TAtlasWelcomeDiscoverFrame;
    begin
      Frame := TAtlasWelcomeDiscoverFrame.Create(AOwner);
      Frame.Source := Self;
      Result := Frame;
    end);
  FTitle := '';
  Refresh;
end;

procedure TAtlasIdeDiscover.Stop;
begin
  FStarted := False;
  TAtlasWelcomeViews.Unregister(TAtlasWelcomeIds.cDiscover);
  TAtlasWelcomeSections.Default.Remove(TAtlasWelcomeIds.cDiscover);
  if FInstance = Self then
  begin
    FInstance := nil;
  end;
end;

procedure TAtlasIdeDiscover.Refresh;
var
  mNext: TAtlasWelcomeSection;
begin
  if not FStarted then
  begin
    Exit;
  end;
  mNext := Section;
  // Nur beim ersten Mal anmelden: Add meldet allen Beobachtern, und die rufen wieder Refresh.
  if mNext.Title <> FTitle then
  begin
    FTitle := mNext.Title;
    TAtlasWelcomeSections.Default.Add(mNext);
    Exit;
  end;
  // Eingeschaltete Funktionen können sich geändert haben: Karte neu.
  TAtlasWelcomeSections.Default.Changed(TAtlasWelcomeIds.cDiscover);
end;

function TAtlasIdeDiscover.Section: TAtlasWelcomeSection;
begin
  Result := TAtlasWelcomeSection.Create(TAtlasWelcomeIds.cDiscover, TAtlasDiscoverTexts.TitleText, cOrder,
    TAtlasWelcomeColumn.Right,
    function: Boolean
    begin
      Result := Active;
    end);
end;

function TAtlasIdeDiscover.Active: Boolean;
begin
  Result := TAtlasSettings.Current.WelcomePage and TAtlasSettings.Current.WelcomePageDiscover and
    (Current <> '');
end;

class procedure TAtlasIdeDiscover.UnblockAll;
var
  mUsage: TAtlasCommandUsage;
  mState: TAtlasDiscoverState;
begin
  if TAtlasIdeCommandUsage.Instance <> nil then
  begin
    mUsage := TAtlasIdeCommandUsage.Instance.Usage;
    mState := TAtlasDiscoverState.Parse(mUsage.Section(TAtlasDiscover.cSectionName));
    mState.Blocked := nil;
    mUsage.SetSection(TAtlasDiscover.cSectionName, mState.ToJson);
    TAtlasIdeCommandUsage.Instance.SaveNow;
    if FInstance <> nil then
    begin
      FInstance.FState.Blocked := nil;
      FInstance.Changed;
    end;
  end
  else
  begin
    mUsage := TAtlasCommandUsage.Create;
    try
      mUsage.LoadFromFiles(TAtlasIdeCommandUsage.TipsFile, TAtlasIdeCommandUsage.UsageFile);
      mState := TAtlasDiscoverState.Parse(mUsage.Section(TAtlasDiscover.cSectionName));
      mState.Blocked := nil;
      mUsage.SetSection(TAtlasDiscover.cSectionName, mState.ToJson);
      mUsage.SaveToFiles(TAtlasIdeCommandUsage.TipsFile, TAtlasIdeCommandUsage.UsageFile);
    finally
      mUsage.Free;
    end;
  end;
  TAtlasGuard.Log('Atlas entdecken (#757): Sperren aufgehoben');
end;

class procedure TAtlasIdeDiscover.TryCommand(AId: string);
begin
  if SameText(AId, TAtlasShortcutTips.cPaletteCommandId) then
  begin
    TAtlasIdeHost.ShowPalette;
  end
  else
  begin
    TAtlasIdeHost.ExecuteCommand(AId);
  end;
end;

function TAtlasIdeDiscover.Card(out ACard: TAtlasDiscoverCard): Boolean;
var
  mId, mImage: string;
  mIndex: Integer;
  mList: TAtlasTips;
  mTip: TAtlasTip;
  mCommand: TAtlasCommand;
  mAllowed, mShown: TArray<string>;
  mUsage: TAtlasCommandUsage;
  mTotal: Integer;
  mLastUsed: TDateTime;
begin
  ACard := Default(TAtlasDiscoverCard);
  mId := Current;
  mList := Tips;
  mIndex := TAtlasTipCatalog.IndexOf(mList, mId);
  if mIndex < 0 then
  begin
    Exit(False);
  end;
  mTip := mList[mIndex];
  ACard.Id := mTip.Id;
  ACard.Title := mTip.TitleIn(English);
  ACard.Text := mTip.TextIn(English);
  // Tatsächliche Belegung aus der Palette (#520), nicht aus tips.json.
  if FindCommand(mTip.Command, mCommand) then
  begin
    ACard.KeyText := mCommand.ShortCut;
  end;
  mImage := '';
  if TAtlasIdeCommandUsage.Instance <> nil then
  begin
    mImage := TAtlasTipCatalog.FileIn(TAtlasIdeCommandUsage.Instance.Folder, mTip.Image);
  end;
  if (mImage <> '') and FileExists(mImage) then
  begin
    ACard.ImageFile := mImage;
  end;
  mUsage := nil;
  if TAtlasIdeCommandUsage.Instance <> nil then
  begin
    mUsage := TAtlasIdeCommandUsage.Instance.Usage;
  end;
  mTotal := TAtlasDiscover.UsageOf(mTip, mUsage, mLastUsed);
  ACard.Age := TAtlasPageRules.Cards.TipAge(Tracking and (mUsage <> nil), mTotal, mLastUsed, Now);
  ACard.CanTry := (SamplePath(mTip) <> '') or CanRun(mTip.TryId);
  mAllowed := AllowedIds;
  mShown := TAtlasDiscover.Effective(FQueue, mAllowed);
  ACard.Position := TAtlasDiscover.IndexIn(mShown, mTip.Id) + 1;
  ACard.Count := Length(mShown);
  Result := True;
end;

procedure TAtlasIdeDiscover.TryTip(const AId: string);
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      mList: TAtlasTips;
      mIndex: Integer;
    begin
      mList := Tips;
      mIndex := TAtlasTipCatalog.IndexOf(mList, AId);
      if mIndex >= 0 then
      begin
        TryFound(mList[mIndex]);
      end;
    end);
end;

procedure TAtlasIdeDiscover.NextTip(const AId: string);
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      Next: string;
    begin
      EnsureQueue;
      Next := TAtlasDiscover.NextAfter(FQueue, AllowedIds, AId);
      if Next = '' then
      begin
        Exit;
      end;
      FCurrent := Next;
      FState.Last := Next;
      StoreState(False);
      Changed;
    end);
end;

procedure TAtlasIdeDiscover.BlockTip(const AId: string);
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      Next: string;
    begin
      EnsureQueue;
      // Erst den nächsten bestimmen: Nach dem Sperren steht AId nicht mehr unter den erlaubten.
      Next := TAtlasDiscover.NextAfter(FQueue, AllowedIds, AId);
      FState.Block(AId);
      Next := TAtlasDiscoverSteps.AfterBlock(Next, AId);
      FCurrent := Next;
      if Next <> '' then
      begin
        FState.Last := Next;
      end;
      // Dauerhaft: sofort speichern, auch gegen einen Absturz.
      StoreState(True);
      TAtlasGuard.Log('Atlas entdecken (#757): Tipp gesperrt');
      Changed;
    end);
end;

end.
