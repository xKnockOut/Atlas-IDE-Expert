/// <summary>Fortschritt der Ursachensuche: Feld der Atlas-Statusleiste mit „Abbrechen“ und Zeile in „Atlas-Tests“.
/// </summary>
/// <remarks>
/// Fortschritt der Suchen nach dem verursachenden Commit (#3932) und der verursachenden Änderung (#4003): „Schritt 3
/// von etwa 5 · 4 min“ als eigenes Feld der Atlas-Statusleiste und im Fenster „Atlas-Tests“. Ein Takt je Sekunde
/// führt die Zeit nach; gesetzt wird nur, was sich geändert hat. Klick und Rechtsklick auf das Feld öffnen das Menü
/// mit „Suche abbrechen“, danach mit „Nicht auf das Aufräumen warten“. Am Ende verschwindet das Feld, und Base hält
/// keinen Klick mehr. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.BreakingProgress;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Tests.Testing.Contract.Ide;

type
  /// <summary>Zeitgeber mit dem Takt ATick alle AIntervalMs.</summary>
  TAtlasBreakingTickerFunc = reference to function(AIntervalMs: Cardinal; const ATick: TProc): IAtlasTestsTicker;
  /// <summary>Kontextmenü mit dem einen Eintrag ACaption an APoint (Bildschirm); AChosen bei seiner Wahl.</summary>
  TAtlasBreakingPopupProc = reference to procedure(const APoint: TPoint; const ACaption: string;
    const AChosen: TProc);

  /// <summary>Was der Fortschritt von der IDE braucht.</summary>
  TAtlasBreakingProgressHooks = record
    /// <summary>Zeitgeber im Hauptthread.</summary>
    NewTicker: TAtlasBreakingTickerFunc;
    /// <summary>Kontextmenü des Statusfelds.</summary>
    Popup: TAtlasBreakingPopupProc;
    /// <summary>Zeile im Fenster „Atlas-Tests“; '' = wieder der Stand der Tests.</summary>
    ShowInWindow: TProc<string>;
  end;

  /// <summary>Fortschritt einer laufenden Suche.</summary>
  TAtlasBreakingProgress = class
  public const
    /// <summary>Kennung des Felds der Statusleiste.</summary>
    cStatusId = 'atlas.tests.breaking';
  private const
    /// <summary>Abstand der Takte.</summary>
    cTickMs = 1000;
  private
    /// <summary>Dienste der IDE.</summary>
    FHooks: TAtlasBreakingProgressHooks;
    /// <summary>„Suche abbrechen“ gewählt.</summary>
    FOnCancel: TProc;
    /// <summary>Takt; nil, wenn nichts läuft.</summary>
    FTicker: IAtlasTestsTicker;
    /// <summary>Tooltip des Felds.</summary>
    FHint: string;
    /// <summary>Laufender Schritt; 0 = noch keiner.</summary>
    FDone: Integer;
    /// <summary>Geschätzte Schritte.</summary>
    FTotal: Integer;
    /// <summary>Abbruch verlangt?</summary>
    FCancelling: Boolean;
    /// <summary>Beginn der Suche (TAtlasTicks).</summary>
    FStartedAt: UInt64;
    /// <summary>Zuletzt gezeigter Text; '' = kein Feld.</summary>
    FShown: string;
    /// <summary>Takt: Text neu zeigen.</summary>
    procedure Tick;
    /// <summary>Text zeigen, wenn er sich geändert hat.</summary>
    procedure Show;
    /// <summary>Text zum jetzigen Stand.</summary>
    function CurrentText: string;
    // Ohne const: TProc<TPoint> nimmt keine Methode mit const-Parameter (E2010).
    /// <summary>Klick auf das Feld: Menü mit „Suche abbrechen“ an APoint, nach dem Abbrechen mit dem sofortigen Ende.
    /// </summary>
    procedure Clicked(APoint: TPoint);
  public
    /// <summary>AOnCancel bei „Suche abbrechen“; er darf auch nach dem Ende dieses Objekts kommen.</summary>
    constructor Create(const AHooks: TAtlasBreakingProgressHooks; const AOnCancel: TProc);
    /// <summary>Entfernt das Feld.</summary>
    destructor Destroy; override;
    /// <summary>Suche beginnt; AHint ist der Tooltip des Felds.</summary>
    procedure Start(const AHint: string);
    /// <summary>Schritt ADone von etwa ATotal. True, wenn es ein neuer Schritt ist.</summary>
    function Step(ADone, ATotal: Integer): Boolean;
    /// <summary>Abbruch verlangt: Das Feld sagt es, bis die Suche endet.</summary>
    procedure Cancelling;
    /// <summary>Suche zu Ende: Feld und Zeile im Fenster entfernen.</summary>
    procedure Stop;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Tests.Testing.Internals.BreakingReport,
  Atlas.IDE.Tests.Testing.Internals.BreakingTexts,
  Atlas.IDE.Tests.Testing.Internals.Host;

const
  /// <summary>Millisekunden je Sekunde.</summary>
  cMsPerSecond = 1000;

{ TAtlasBreakingProgress }

constructor TAtlasBreakingProgress.Create(const AHooks: TAtlasBreakingProgressHooks; const AOnCancel: TProc);
begin
  inherited Create;
  FHooks := AHooks;
  FOnCancel := AOnCancel;
end;

destructor TAtlasBreakingProgress.Destroy;
begin
  Stop;
  inherited Destroy;
end;

procedure TAtlasBreakingProgress.Start(const AHint: string);
begin
  Stop;
  FHint := AHint;
  FDone := 0;
  FTotal := 0;
  FCancelling := False;
  FStartedAt := TAtlasTicks.Now;
  FTicker := FHooks.NewTicker(cTickMs, Tick);
  FTicker.Start;
  Show;
end;

function TAtlasBreakingProgress.Step(ADone, ATotal: Integer): Boolean;
begin
  Result := (ADone > 0) and (ADone <> FDone);
  FDone := ADone;
  FTotal := ATotal;
  Show;
end;

procedure TAtlasBreakingProgress.Cancelling;
begin
  FCancelling := True;
  Show;
end;

procedure TAtlasBreakingProgress.Stop;
begin
  if FTicker <> nil then
  begin
    FTicker.Stop;
    FTicker := nil;
  end;
  if FShown <> '' then
  begin
    FShown := '';
    TAtlasTestsHost.SetStatusItem(TAtlasStatusExtra.Make(cStatusId, '', '', nil));
    FHooks.ShowInWindow('');
  end;
end;

procedure TAtlasBreakingProgress.Tick;
begin
  TAtlasGuard.Run(TAtlasFeature.Build, Show);
end;

function TAtlasBreakingProgress.CurrentText: string;
begin
  if FCancelling then
  begin
    Exit(TAtlasBreakingStrings.Text(TAtlasBreakingTextId.Cancelling));
  end;
  Result := TAtlasBreakingReport.StatusText(FDone, FTotal,
    Integer(TAtlasTicks.Since(FStartedAt) div cMsPerSecond));
end;

procedure TAtlasBreakingProgress.Show;
var
  mText: string;
  mExtra: TAtlasStatusExtra;
begin
  mText := CurrentText;
  if (FTicker = nil) or (mText = FShown) then
  begin
    Exit;
  end;
  FShown := mText;
  mExtra := TAtlasStatusExtra.Make(cStatusId, mText, FHint, Clicked);
  mExtra.OnContext := Clicked;
  TAtlasTestsHost.SetStatusItem(mExtra);
  FHooks.ShowInWindow(mText);
end;

procedure TAtlasBreakingProgress.Clicked(APoint: TPoint);
const
  cItems: array[Boolean] of TAtlasBreakingTextId = (TAtlasBreakingTextId.CancelItem,
    TAtlasBreakingTextId.CancelNowItem);
begin
  FHooks.Popup(APoint, TAtlasBreakingStrings.Text(cItems[FCancelling]), FOnCancel);
end;

end.
