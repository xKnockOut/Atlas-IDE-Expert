/// <summary>Eigenes Desktop-Layout im Formular-Designer, ohne VCL und Windows: entscheidet je Takt, ob ein anderes
/// Layout geladen wird.</summary>
/// <remarks>
/// Eigenes Desktop-Layout im Formular-Designer (#2079), ohne VCL und Windows:
/// entscheidet je Takt, ob die IDE ein anderes Layout laden soll. Das Laden
/// selbst (Desktop-Auswahlfeld der IDE) gehört nicht hierher.
/// - Entprellen: Erst wenn die Ansicht (Code oder Designer) Delay ms stehen
///   bleibt, zählt sie. Schnelles Hin- und Herschalten mit F12 löst nichts aus.
/// - Designer: Das aktuelle Layout wird gemerkt, dann das Designer-Layout
///   geladen. Ist es schon aktiv, passiert nichts. Fehlt es, gibt es einmal je
///   Name die Meldung Missing.
/// - Code: Zurück geht es nur, solange das Designer-Layout noch aktiv ist (hat
///   man im Designer selbst ein anderes gewählt, bleibt es), und zwar auf das
///   gemerkte Layout (Previous) oder das Standard-Layout der IDE (IdeDefault).
/// - Während einer Debug-Sitzung (SkipWhileDebugging) und solange ein Projekt
///   lädt, wird nicht umgeschaltet; danach wird die Ansicht neu geprüft, denn
///   die IDE hat ihr Debug-Layout geladen und wieder verlassen.
/// - Während eines Builds (auch „Alle erzeugen“ mit seinem Fortschrittsdialog)
///   ruht der Schalter ganz: Er erhebt nichts und vergisst nichts; danach geht
///   es mit dem Stand von vorher weiter.
/// - Due sagt, ob ein Takt entscheiden muss; nur dann braucht Decide die
///   Layouts (CurrentLayout, Layouts, DefaultLayout). Die Anbindung an die IDE
///   liest das Desktop-Auswahlfeld also nicht in jedem Takt, sondern nur im
///   Augenblick des Umschaltens.
/// - Ausgeschaltet vergisst der Schalter alles; beim Einschalten zählt die
///   aktuelle Ansicht wie ein frischer Wechsel.</remarks>
unit Atlas.IDE.Designer.Forms.DesktopSwitch;

interface

uses
  Atlas.IDE.Designer.Forms.Contract.DesktopSwitch,
  Atlas.IDE.Designer.Forms.Instances;

type
  TAtlasDesktopSwitch = class
  private
    FView: TAtlasDesktopView;
    FSince: UInt64;
    FApplied: TAtlasDesktopView;
    FRemembered: string;
    FMissing: string;
    FWasEnabled: Boolean;
    /// <summary>Wechsel in den Designer: merkt das aktuelle Layout und lädt das Designer-Layout, wenn es das gibt und
    /// es nicht schon gilt.</summary>
    function ToDesigner(const AOptions: TAtlasDesktopSwitchOptions;
      const AState: TAtlasDesktopState): TAtlasDesktopAction;
    /// <summary>Wechsel in den Code: kehrt vom Designer-Layout zum gemerkten oder zum Vorgabe-Layout der IDE
    /// zurück.</summary>
    function ToCode(const AOptions: TAtlasDesktopSwitchOptions; const AState: TAtlasDesktopState): TAtlasDesktopAction;
  public
    /// <summary>Alles vergessen (gemerktes Layout, Entprellen, gemeldetes fehlendes Layout).</summary>
    procedure Reset;
    /// <summary>Ein Takt: was jetzt zu tun ist. Load heißt, die IDE soll Layout laden.</summary>
    function Step(const AOptions: TAtlasDesktopSwitchOptions; const AState: TAtlasDesktopState): TAtlasDesktopAction;
    /// <summary>Erster Teil eines Takts (Entprellen, Ruhe beim Build, Debuggen und Projektladen): Muss jetzt
    /// entschieden werden? Braucht von AState nur View, Ticks, Debugging, ProjectLoading und Building.</summary>
    function Due(const AOptions: TAtlasDesktopSwitchOptions; const AState: TAtlasDesktopState): Boolean;
    /// <summary>Zweiter Teil eines Takts, nur nach Due = True: Laden, Meldung oder nichts. Braucht zusätzlich
    /// CurrentLayout, Layouts und (bei IdeDefault) DefaultLayout.</summary>
    function Decide(const AOptions: TAtlasDesktopSwitchOptions; const AState: TAtlasDesktopState): TAtlasDesktopAction;
    /// <summary>Layout, das beim Wechsel in den Designer aktiv war; leer ohne.</summary>
    property Remembered: string read FRemembered;
  end;

  TAtlasDesktopLayouts = class
  public
    /// <summary>Gibt es AName in ALayouts (ohne Groß-/Kleinschreibung)?</summary>
    class function Contains(const ALayouts: TArray<string>; const AName: string): Boolean; static;
    /// <summary>Stelle von AName in ALayouts (ohne Groß-/Kleinschreibung, ohne Leerzeichen an den Enden); -1, wenn
    /// AName fehlt oder leer ist. Die Auswahlliste der Optionsseite wählt damit den gespeicherten Namen.</summary>
    class function IndexOf(const ALayouts: TArray<string>; const AName: string): Integer; static;
    /// <summary>Echte Layouts aus den Einträgen des Desktop-Auswahlfelds: ohne leere und ohne „&lt;kein&gt;“.</summary>
    class function Usable(const AItems: TArray<string>): TArray<string>; static;
    /// <summary>Anzeigename in ALayouts zum gespeicherten Namen AStored (Registry Session\DefaultDesktopName).
    /// Die mitgelieferten Layouts stehen dort englisch (Default Layout), das Auswahlfeld zeigt sie in der Sprache
    /// der IDE (Standard-Layout); verglichen wird zuerst genau, dann ohne Leer- und Bindestriche, dann über die
    /// bekannten Übersetzungen. Leer, wenn nichts passt.</summary>
    class function DisplayName(const ALayouts: TArray<string>; const AStored: string): string; static;
  end;

  /// <summary>IAtlasDesktopLayouts über die Klassenmethoden von TAtlasDesktopLayouts (für das Hosting).</summary>
  TAtlasDesktopLayoutsService = class(TInterfacedObject, IAtlasDesktopLayouts)
  public
    /// <inheritdoc/>
    function Usable(const AItems: TArray<string>): TArray<string>;
    /// <inheritdoc/>
    function DisplayName(const ALayouts: TArray<string>; const AStored: string): string;
  end;

  /// <summary>TAtlasDesktopSwitch als IAtlasDesktopSwitch für das Hosting.</summary>
  TAtlasDesktopSwitchInstance = class(TAtlasHeldInstance<TAtlasDesktopSwitch>, IAtlasDesktopSwitch)
  public
    /// <inheritdoc/>
    procedure Reset;
    /// <inheritdoc/>
    function Step(const AOptions: TAtlasDesktopSwitchOptions; const AState: TAtlasDesktopState): TAtlasDesktopAction;
    /// <inheritdoc/>
    function Due(const AOptions: TAtlasDesktopSwitchOptions; const AState: TAtlasDesktopState): Boolean;
    /// <inheritdoc/>
    function Decide(const AOptions: TAtlasDesktopSwitchOptions; const AState: TAtlasDesktopState): TAtlasDesktopAction;
    /// <inheritdoc/>
    function GetRemembered: string;
  end;

  /// <summary>IAtlasDesktopSwitches über die Klassen dieser Unit.</summary>
  TAtlasDesktopSwitchesService = class(TInterfacedObject, IAtlasDesktopSwitches)
  public
    /// <inheritdoc/>
    function New: IAtlasDesktopSwitch;
  end;

implementation

uses
  System.SysUtils;

const
  /// <summary>Mitgelieferte Layouts: Name in der Registry (ohne Leer- und Bindestriche, klein), dann die
  /// Anzeigenamen in anderen Sprachen der IDE.</summary>
  cKnownLayouts: array[0..2, 0..2] of string = (
    ('defaultlayout', 'Standard-Layout', 'Disposition par défaut'),
    ('startuplayout', 'Start-Layout', 'Disposition de démarrage'),
    ('debuglayout', 'Debug-Layout', 'Disposition de débogage'));

{ TAtlasDesktopAction }

function LoadAction(const ALayout: string; AToDesigner: Boolean): TAtlasDesktopAction;
begin
  Result := TAtlasDesktopAction.Nothing;
  Result.Kind := TAtlasDesktopActionKind.Load;
  Result.Layout := ALayout;
  Result.ToDesigner := AToDesigner;
end;

{ TAtlasDesktopLayouts }

class function TAtlasDesktopLayouts.Contains(const ALayouts: TArray<string>; const AName: string): Boolean;
var
  mLayout: string;
begin
  Result := False;
  for mLayout in ALayouts do
  begin
    if SameText(mLayout, AName) then
    begin
      Exit(True);
    end;
  end;
end;

class function TAtlasDesktopLayouts.IndexOf(const ALayouts: TArray<string>; const AName: string): Integer;
var
  mName: string;
  mIndex: Integer;
begin
  Result := -1;
  mName := Trim(AName);
  if mName = '' then
  begin
    Exit;
  end;
  for mIndex := 0 to High(ALayouts) do
  begin
    if SameText(Trim(ALayouts[mIndex]), mName) then
    begin
      Exit(mIndex);
    end;
  end;
end;

class function TAtlasDesktopLayouts.Usable(const AItems: TArray<string>): TArray<string>;
var
  mItem: string;
  mCount: Integer;
begin
  SetLength(Result, Length(AItems));
  mCount := 0;
  for mItem in AItems do
  begin
    if (Trim(mItem) <> '') and not mItem.StartsWith('<') then
    begin
      Result[mCount] := mItem;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

/// <summary>Name ohne Leer- und Bindestriche, klein.</summary>
function Compact(const AName: string): string;
begin
  Result := AName.Replace(' ', '').Replace('-', '').ToLower;
end;

/// <summary>Bekannte Anzeigenamen des mitgelieferten Layouts AStored (englischer Name) in anderen Sprachen der IDE.
/// </summary>
function Translations(const AStored: string): TArray<string>;
var
  mRow: Integer;
  mColumn: Integer;
begin
  Result := nil;
  for mRow := Low(cKnownLayouts) to High(cKnownLayouts) do
  begin
    if Compact(AStored) = cKnownLayouts[mRow, 0] then
    begin
      SetLength(Result, High(cKnownLayouts[mRow]));
      for mColumn := 1 to High(cKnownLayouts[mRow]) do
      begin
        Result[mColumn - 1] := cKnownLayouts[mRow, mColumn];
      end;
      Exit;
    end;
  end;
end;

class function TAtlasDesktopLayouts.DisplayName(const ALayouts: TArray<string>; const AStored: string): string;
var
  mLayout: string;
  mTranslation: string;
begin
  Result := '';
  if Trim(AStored) = '' then
  begin
    Exit;
  end;
  for mLayout in ALayouts do
  begin
    if SameText(mLayout, AStored) then
    begin
      Exit(mLayout);
    end;
  end;
  for mLayout in ALayouts do
  begin
    if Compact(mLayout) = Compact(AStored) then
    begin
      Exit(mLayout);
    end;
  end;
  for mTranslation in Translations(AStored) do
  begin
    for mLayout in ALayouts do
    begin
      if Compact(mLayout) = Compact(mTranslation) then
      begin
        Exit(mLayout);
      end;
    end;
  end;
end;

{ TAtlasDesktopSwitch }

function TAtlasDesktopSwitch.ToDesigner(const AOptions: TAtlasDesktopSwitchOptions;
  const AState: TAtlasDesktopState): TAtlasDesktopAction;
begin
  Result := TAtlasDesktopAction.Nothing;
  FApplied := TAtlasDesktopView.Designer;
  if SameText(AState.CurrentLayout, AOptions.DesignerLayout) then
  begin
    Exit;
  end;
  if not TAtlasDesktopLayouts.Contains(AState.Layouts, AOptions.DesignerLayout) then
  begin
    // Einmal je Name melden, nicht bei jedem Wechsel in den Designer.
    if not SameText(FMissing, AOptions.DesignerLayout) then
    begin
      FMissing := AOptions.DesignerLayout;
      Result.Kind := TAtlasDesktopActionKind.Missing;
      Result.Layout := AOptions.DesignerLayout;
    end;
    Exit;
  end;
  FRemembered := AState.CurrentLayout;
  Result := LoadAction(AOptions.DesignerLayout, True);
end;

function TAtlasDesktopSwitch.ToCode(const AOptions: TAtlasDesktopSwitchOptions;
  const AState: TAtlasDesktopState): TAtlasDesktopAction;
var
  mTarget: string;
begin
  Result := TAtlasDesktopAction.Nothing;
  FApplied := TAtlasDesktopView.Code;
  // Nur zurück, solange das Designer-Layout aktiv ist; ein im Designer selbst gewähltes Layout bleibt.
  if not SameText(AState.CurrentLayout, AOptions.DesignerLayout) then
  begin
    FRemembered := '';
    Exit;
  end;
  if AOptions.ReturnTo = TAtlasDesktopReturn.IdeDefault then
  begin
    mTarget := AState.DefaultLayout;
  end
  else
  begin
    mTarget := FRemembered;
  end;
  FRemembered := '';
  if (mTarget = '') or SameText(mTarget, AOptions.DesignerLayout) or
    not TAtlasDesktopLayouts.Contains(AState.Layouts, mTarget) then
  begin
    Exit;
  end;
  Result := LoadAction(mTarget, False);
end;

procedure TAtlasDesktopSwitch.Reset;
begin
  FView := TAtlasDesktopView.Unknown;
  FSince := 0;
  FApplied := TAtlasDesktopView.Unknown;
  FRemembered := '';
  FMissing := '';
end;

function TAtlasDesktopSwitch.Step(const AOptions: TAtlasDesktopSwitchOptions;
  const AState: TAtlasDesktopState): TAtlasDesktopAction;
begin
  Result := TAtlasDesktopAction.Nothing;
  if Due(AOptions, AState) then
  begin
    Result := Decide(AOptions, AState);
  end;
end;

function TAtlasDesktopSwitch.Due(const AOptions: TAtlasDesktopSwitchOptions; const AState: TAtlasDesktopState): Boolean;
begin
  Result := False;
  if not AOptions.Enabled or (AOptions.DesignerLayout = '') then
  begin
    if FWasEnabled then
    begin
      Reset;
    end;
    FWasEnabled := False;
    Exit;
  end;
  FWasEnabled := True;
  if AState.Building then
  begin
    // Mitten im Build nichts erheben und nichts vergessen: Die IDE lädt Packages neu und lässt Nachrichten nur
    // über ihren Fortschrittsdialog laufen.
    Exit;
  end;
  if AState.View <> FView then
  begin
    FView := AState.View;
    FSince := AState.Ticks;
    Exit;
  end;
  if (FView = TAtlasDesktopView.Unknown) or (FView = FApplied) or (AState.Ticks < FSince) or
    (AState.Ticks - FSince < UInt64(AOptions.Delay)) then
  begin
    Exit;
  end;
  if (AState.Debugging and AOptions.SkipWhileDebugging) or AState.ProjectLoading then
  begin
    // Die IDE wechselt beim Debuggen selbst; danach die Ansicht neu prüfen.
    FApplied := TAtlasDesktopView.Unknown;
  end
  else
  begin
    Result := True;
  end;
end;

function TAtlasDesktopSwitch.Decide(const AOptions: TAtlasDesktopSwitchOptions;
  const AState: TAtlasDesktopState): TAtlasDesktopAction;
begin
  if FView = TAtlasDesktopView.Designer then
  begin
    Result := ToDesigner(AOptions, AState);
  end
  else
  begin
    Result := ToCode(AOptions, AState);
  end;
end;

{ TAtlasDesktopLayoutsService }

function TAtlasDesktopLayoutsService.Usable(const AItems: TArray<string>): TArray<string>;
begin
  Result := TAtlasDesktopLayouts.Usable(AItems);
end;

function TAtlasDesktopLayoutsService.DisplayName(const ALayouts: TArray<string>; const AStored: string): string;
begin
  Result := TAtlasDesktopLayouts.DisplayName(ALayouts, AStored);
end;

{ TAtlasDesktopSwitchInstance }

procedure TAtlasDesktopSwitchInstance.Reset;
begin
  FImpl.Reset;
end;

function TAtlasDesktopSwitchInstance.Step(const AOptions: TAtlasDesktopSwitchOptions;
  const AState: TAtlasDesktopState): TAtlasDesktopAction;
begin
  Result := FImpl.Step(AOptions, AState);
end;

function TAtlasDesktopSwitchInstance.Due(const AOptions: TAtlasDesktopSwitchOptions;
  const AState: TAtlasDesktopState): Boolean;
begin
  Result := FImpl.Due(AOptions, AState);
end;

function TAtlasDesktopSwitchInstance.Decide(const AOptions: TAtlasDesktopSwitchOptions;
  const AState: TAtlasDesktopState): TAtlasDesktopAction;
begin
  Result := FImpl.Decide(AOptions, AState);
end;

function TAtlasDesktopSwitchInstance.GetRemembered: string;
begin
  Result := FImpl.Remembered;
end;

{ TAtlasDesktopSwitchesService }

function TAtlasDesktopSwitchesService.New: IAtlasDesktopSwitch;
begin
  Result := TAtlasDesktopSwitchInstance.Create(TAtlasDesktopSwitch.Create, True);
end;

end.
