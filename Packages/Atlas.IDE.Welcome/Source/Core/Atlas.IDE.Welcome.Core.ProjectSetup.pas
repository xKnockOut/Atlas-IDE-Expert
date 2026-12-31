/// <summary>Bereich „Projekt für Atlas einrichten“: Zustand der Karte, Knöpfe, Laufzeit und Zeilen der
/// Pfadprüfung.</summary>
/// <remarks>
/// Bereich „&lt;Projekt&gt; für Atlas einrichten“ der Willkommensseite (#759), ohne
/// VCL und Open Tools API: Zustand der Karte, wann Karte und Knöpfe „Neu mit
/// Atlas“ erscheinen, Laufzeit der Schritte und die Zeilen der Pfadprüfung.
///
/// Ziel ist das aktive Projekt der IDE, ohne offenes Projekt das oberste der
/// Liste „Projekte“ (das auch eine Projektgruppe sein kann). Die Karte
/// erscheint, wenn welcomePage.projectSetup an ist und das Ziel nicht
/// vollständig eingerichtet und nicht abgewählt ist (TAtlasProjectSetups.
/// NeedsCard). Die Knöpfe „Neu mit Atlas“ brauchen welcomePage.newFromTemplate
/// und ein offenes Projekt; sie stehen auch ohne Karte da (Titel dann „Neu mit
/// Atlas“). welcomePage.projectSetup aus schaltet beides ab.
///
/// Projektgruppe: Die Pfadprüfung läuft für jedes Projekt der Gruppe, die Funde
/// stehen je Projekt in dessen Zusammenfassung. Combined fasst sie für die
/// Karte zusammen (Zahlen summiert, Funde mit Projektname, Pfade relativ zum
/// Ordner der Gruppe); erledigt ist der Schritt erst, wenn jedes Projekt
/// geprüft ist und keins einen sicheren Fund hat.
/// Unsichere Funde (Suchpfad mit unbekanntem Makro übersprungen) stehen mit
/// den Makros in der Karte, zählen aber nicht als offener Schritt.</remarks>
unit Atlas.IDE.Welcome.Core.ProjectSetup;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.Projects.Setup,
  Atlas.IDE.Welcome.Core.PathCheck,
  Atlas.Plugin.Generate.Contract;

type
  /// <summary>Ende des Baseline-Laufs im Hauptthread; ATotal und AFiles nur mit ASucceeded.</summary>
  TAtlasSetupBaselineDone = reference to procedure(ASucceeded: Boolean; ATotal, AFiles: Integer;
    const AError: string);
  /// <summary>Startet atlas.updateBaseline für AProject; '' = gestartet, sonst der Grund in der Sprache der
  /// Oberfläche (ADone kommt dann nicht).</summary>
  TAtlasSetupBaselineStart = reference to function(const AProject: string;
    const ADone: TAtlasSetupBaselineDone): string;
  TAtlasSetupNewFile = reference to procedure(AKind: TAtlasNewFileKind);

{$SCOPEDENUMS ON}
  /// <summary>Was Refresh meldet: neu anmelden (Titel geändert), neu ordnen (Karte erscheint oder verschwindet)
  /// oder nur den Bereich neu zeichnen.</summary>
  TAtlasSetupRefresh = (Announce, Reorder, Redraw);
{$SCOPEDENUMS OFF}

  /// <summary>Projekt einer Gruppe mit seinem Abschnitt "setup".</summary>
  TAtlasSetupMember = record
    Project: string;
    Setup: TAtlasProjectSetup;
  end;

  TAtlasWelcomeSetup = class
  public
    /// <summary>Karte zeigen? ASetupOn = welcomePage.projectSetup.</summary>
    class function ShowCard(ASetupOn: Boolean; const AFacts: TAtlasSetupFacts): Boolean; static;
    /// <summary>Knöpfe „Neu mit Atlas“ zeigen? Brauchen ein offenes Projekt.</summary>
    class function ShowNew(ASetupOn, ANewOn, AProjectOpen: Boolean): Boolean; static;
    /// <summary>AFileName relativ zum Ordner von AProject, wenn er darin liegt; sonst unverändert.</summary>
    class function Relative(const AProject, AFileName: string): string; static;
    /// <summary>Dateiname ohne Ordner und Endung.</summary>
    class function NameOf(const AProject: string): string; static;
    /// <summary>Abschnitt "setup" nach einer Prüfung: „nicht mehr fragen“ aus APrevious bleibt, Funde mit Pfaden
    /// relativ zu AProject, je Liste höchstens TAtlasProjectSetup.cMaxFindings.</summary>
    class function Checked(const APrevious: TAtlasProjectSetup; const AProject: string;
      const AResult: TAtlasPathCheckResult; AAtUtc: TDateTime): TAtlasProjectSetup; static;
    /// <summary>Abschnitt "rules" nach dem Erzeugen der Baseline: Alle Treffer stehen darin, neue gibt es keine.
    /// </summary>
    class procedure BaselineWritten(var ARules: TAtlasProjectRules; AAtUtc: TDateTime); static;
    /// <summary>.groupproj?</summary>
    class function IsGroup(const AProject: string): Boolean; static;
    /// <summary>Abschnitt "setup" einer Gruppe für die Karte: „nicht mehr fragen“ aus AGroup, Prüfung aus
    /// AMembers zusammengefasst (Pfade relativ zum Ordner von AGroupProject, Projektname je Fund). Geprüft
    /// nur, wenn alle Projekte geprüft sind; AChecked = Zahl der geprüften.</summary>
    class function Combined(const AGroupProject: string; const AGroup: TAtlasProjectSetup;
      const AMembers: TArray<TAtlasSetupMember>; out AChecked: Integer): TAtlasProjectSetup; static;
    /// <summary>Zeilenenden als CRLF wie die übrigen Dateien eines Delphi-Projekts.</summary>
    class function WithCrLf(const AText: string): string; static;
    /// <summary>Nach Refresh: neuer Titel ATitle gegenüber dem angemeldeten AOldTitle, Karte gezeigt (AShown)
    /// gegenüber vorher (AWasShown).</summary>
    class function RefreshStep(const ATitle, AOldTitle: string; AShown, AWasShown: Boolean): TAtlasSetupRefresh;
      static;
  end;

  /// <summary>Summen einer Pfadprüfung über alle Projekte (nur Zahlen, fürs Protokoll).</summary>
  TAtlasSetupPathTotals = record
    Files: Integer;
    Units: Integer;
    Defines: Integer;
    Uncertain: Integer;
    /// <summary>Zählt Dateien, fehlende Units, Defines ohne Quelle und unsichere Funde der Prüfung ACheck
    /// hinzu.</summary>
    procedure Add(const ACheck: TAtlasPathCheckResult);
  end;

implementation

uses
  Atlas.Text.Arrays,
  Atlas.Text.PathKeys;

{ TAtlasWelcomeSetup }

class function TAtlasWelcomeSetup.ShowCard(ASetupOn: Boolean; const AFacts: TAtlasSetupFacts): Boolean;
begin
  Result := ASetupOn and TAtlasProjectSetups.NeedsCard(AFacts);
end;

class function TAtlasWelcomeSetup.ShowNew(ASetupOn, ANewOn, AProjectOpen: Boolean): Boolean;
begin
  Result := ASetupOn and ANewOn and AProjectOpen;
end;

class function TAtlasWelcomeSetup.Relative(const AProject, AFileName: string): string;
var
  mFolder: string;
  mIndex: Integer;
begin
  Result := AFileName;
  mFolder := '';
  for mIndex := Length(AProject) downto 1 do
  begin
    if CharInSet(AProject[mIndex], ['\', '/']) then
    begin
      mFolder := Copy(AProject, 1, mIndex);
      Break;
    end;
  end;
  if TPathKeys.IsInside(AFileName, mFolder) then
  begin
    Result := Copy(AFileName, Length(mFolder) + 1, MaxInt);
  end;
end;

class function TAtlasWelcomeSetup.NameOf(const AProject: string): string;
var
  mSummary: TAtlasProjectSummary;
begin
  mSummary := TAtlasProjectSummary.Create(AProject);
  Result := mSummary.Name;
end;

class function TAtlasWelcomeSetup.Checked(const APrevious: TAtlasProjectSetup; const AProject: string;
  const AResult: TAtlasPathCheckResult; AAtUtc: TDateTime): TAtlasProjectSetup;

  function Findings(const AList: TArray<TAtlasPathFinding>): TArray<TAtlasSetupFinding>;
  var
    mItem: TAtlasPathFinding;
    mFinding: TAtlasSetupFinding;
  begin
    Result := nil;
    for mItem in AList do
    begin
      if Length(Result) >= TAtlasProjectSetup.cMaxFindings then
      begin
        Break;
      end;
      mFinding := Default(TAtlasSetupFinding);
      mFinding.Name := mItem.Name;
      mFinding.FileName := Relative(AProject, mItem.FileName);
      mFinding.Line := mItem.Line;
      mFinding.Count := mItem.Count;
      mFinding.Uncertain := mItem.Uncertain;
      mFinding.Note := mItem.Note;
      Result := Result + [mFinding];
    end;
  end;

begin
  Result := APrevious;
  Result.Known := True;
  Result.Checked := True;
  Result.CheckedAt := AAtUtc;
  Result.Files := AResult.Files;
  Result.Unreadable := AResult.Unreadable;
  Result.MissingUnitCount := Length(AResult.MissingUnits);
  Result.UndefinedDefineCount := Length(AResult.UndefinedDefines);
  Result.MissingUnits := Findings(AResult.MissingUnits);
  Result.UndefinedDefines := Findings(AResult.UndefinedDefines);
  Result.Hints := Findings(AResult.Hints);
  Result.UncertainUnitCount := TAtlasPathCheckResult.UncertainIn(AResult.MissingUnits);
  Result.UncertainDefineCount := TAtlasPathCheckResult.UncertainIn(AResult.UndefinedDefines);
  Result.SkippedMacros := AResult.SkippedMacros;
end;

class procedure TAtlasWelcomeSetup.BaselineWritten(var ARules: TAtlasProjectRules; AAtUtc: TDateTime);
begin
  ARules.Known := True;
  ARules.At := AAtUtc;
  ARules.NewHits := 0;
end;

class function TAtlasWelcomeSetup.IsGroup(const AProject: string): Boolean;
begin
  Result := SameText(ExtractFileExt(AProject), '.groupproj');
end;

/// <summary>Ordner von AFileName mit abschließendem Trenner; '' ohne.</summary>
function FolderWithSlash(const AFileName: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := Length(AFileName) downto 1 do
  begin
    if CharInSet(AFileName[mIndex], ['\', '/']) then
    begin
      Exit(Copy(AFileName, 1, mIndex));
    end;
  end;
end;

function IsAbsolutePath(const APath: string): Boolean;
begin
  Result := ((Length(APath) >= 2) and (APath[2] = ':')) or APath.StartsWith('\\') or APath.StartsWith('/');
end;

/// <summary>Zähler von APart zu ATotal.</summary>
procedure AddCounts(var ATotal: TAtlasProjectSetup; const APart: TAtlasProjectSetup);
begin
  Inc(ATotal.Files, APart.Files);
  Inc(ATotal.Unreadable, APart.Unreadable);
  Inc(ATotal.MissingUnitCount, APart.MissingUnitCount);
  Inc(ATotal.UndefinedDefineCount, APart.UndefinedDefineCount);
  Inc(ATotal.UncertainUnitCount, APart.UncertainUnitCount);
  Inc(ATotal.UncertainDefineCount, APart.UncertainDefineCount);
end;

class function TAtlasWelcomeSetup.Combined(const AGroupProject: string; const AGroup: TAtlasProjectSetup;
  const AMembers: TArray<TAtlasSetupMember>; out AChecked: Integer): TAtlasProjectSetup;

  procedure AddAll(const AMember: TAtlasSetupMember; const AFrom: TArray<TAtlasSetupFinding>;
    var AList: TArray<TAtlasSetupFinding>);
  var
    mFinding: TAtlasSetupFinding;
  begin
    for mFinding in AFrom do
    begin
      if Length(AList) >= TAtlasProjectSetup.cMaxFindings then
      begin
        Exit;
      end;
      AList := AList + [mFinding];
      AList[High(AList)].Project := TAtlasWelcomeSetup.NameOf(AMember.Project);
      // Relativ zum Projekt gespeichert, für die Karte relativ zur Gruppe.
      if (mFinding.FileName <> '') and not IsAbsolutePath(mFinding.FileName) then
      begin
        AList[High(AList)].FileName := TAtlasWelcomeSetup.Relative(AGroupProject,
          FolderWithSlash(AMember.Project) + mFinding.FileName);
      end;
    end;
  end;

var
  mMember: TAtlasSetupMember;
begin
  Result := TAtlasProjectSetup.Empty;
  Result.Known := AGroup.Known;
  Result.Dismissed := AGroup.Dismissed;
  Result.DismissedAt := AGroup.DismissedAt;
  AChecked := 0;
  for mMember in AMembers do
  begin
    if not mMember.Setup.Checked then
    begin
      Continue;
    end;
    Inc(AChecked);
    if mMember.Setup.CheckedAt > Result.CheckedAt then
    begin
      Result.CheckedAt := mMember.Setup.CheckedAt;
    end;
    AddCounts(Result, mMember.Setup);
    AddAll(mMember, mMember.Setup.MissingUnits, Result.MissingUnits);
    AddAll(mMember, mMember.Setup.UndefinedDefines, Result.UndefinedDefines);
    AddAll(mMember, mMember.Setup.Hints, Result.Hints);
    TTextArrays.AddMissingTexts(Result.SkippedMacros, mMember.Setup.SkippedMacros);
  end;
  // Erledigt erst, wenn jedes Projekt geprüft ist.
  Result.Checked := (Length(AMembers) > 0) and (AChecked = Length(AMembers));
  if Result.Checked or (AChecked > 0) then
  begin
    Result.Known := True;
  end;
end;

class function TAtlasWelcomeSetup.WithCrLf(const AText: string): string;
begin
  Result := StringReplace(StringReplace(AText, #13#10, #10, [rfReplaceAll]), #10, #13#10, [rfReplaceAll]);
end;

class function TAtlasWelcomeSetup.RefreshStep(const ATitle, AOldTitle: string; AShown,
  AWasShown: Boolean): TAtlasSetupRefresh;
begin
  if ATitle <> AOldTitle then
  begin
    Result := TAtlasSetupRefresh.Announce;
  end
  else if AShown <> AWasShown then
  begin
    Result := TAtlasSetupRefresh.Reorder;
  end
  else
  begin
    Result := TAtlasSetupRefresh.Redraw;
  end;
end;

{ TAtlasSetupPathTotals }

procedure TAtlasSetupPathTotals.Add(const ACheck: TAtlasPathCheckResult);
begin
  Inc(Files, ACheck.Files);
  Inc(Units, Length(ACheck.MissingUnits));
  Inc(Defines, Length(ACheck.UndefinedDefines));
  Inc(Uncertain, TAtlasPathCheckResult.UncertainIn(ACheck.MissingUnits) +
    TAtlasPathCheckResult.UncertainIn(ACheck.UndefinedDefines));
end;

end.
