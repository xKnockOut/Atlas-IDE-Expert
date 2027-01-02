/// <summary>Prüfung der Kompilierreihenfolge einer Projektgruppe: Verstöße vom Server ins Meldungsfenster, auf Befehl
/// mit Korrektur in der .groupproj.</summary>
/// <remarks>
/// Prüfung der Kompilierreihenfolge einer Projektgruppe (#557): fragt den Server (atlas.server.groupOrder) nach den
/// Verstößen der geöffneten Gruppe und schreibt sie als Zeilen in die Gruppe Atlas des Meldungsfensters (Reihenfolge
/// und Zyklen mit Weg). Auf Befehl (AInteractive) bietet sie je falscher Reihenfolge die Korrektur an: die
/// Abhängigkeit in der .groupproj eintragen; die IDE baut dann zuerst das Package. Vor einem Gruppen-Build nur die
/// Meldungen, ohne Rückfrage. Ohne Verstöße schweigt sie, auf Befehl meldet sie das Ergebnis. Argumente und Antworten
/// des Servers liest und baut Logic (Atlas.IDE.Build.GroupOrder.Providers.View). Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Build.GroupOrder.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.GroupOrder.Contract;

type
  TAtlasGroupOrderService = class
  private
    FServices: TAtlasGroupOrderServices;
    /// <summary>Argumente der Prüfung für die Gruppe AGroup, auf Wunsch (build.checkOutputDirs) mit den
    /// Ausgabeordnern.</summary>
    function CheckArguments(const AGroup: string): string;
    /// <summary>Schreibt den Befund AFinding als Meldung (falsche Reihenfolge oder Zyklus mit Weg).</summary>
    procedure Report(const AFinding: TAtlasGroupOrderFinding);
    /// <summary>Meldet die Befunde zu den Ausgabeordnern aus AAnswer und gibt ihre Zahl zurück.</summary>
    function ReportOutputDirs(const AAnswer: string): Integer;
    /// <summary>Wertet die Antwort zur Gruppe AGroup aus, meldet die Befunde und bietet auf Befehl (AInteractive)
    /// Korrekturen an; ADone erhält die Zahl der Befunde.</summary>
    procedure Answered(const AGroup: string; AInteractive: Boolean; const AAnswer: string;
      const ADone: TProc<Integer>);
    /// <summary>Fragt je falscher Reihenfolge, ob die Abhängigkeit in AGroup eingetragen werden soll, und lässt den
    /// Server die gewählten eintragen.</summary>
    procedure OfferFixes(const AGroup: string; const AFindings: TArray<TAtlasGroupOrderFinding>);
    /// <summary>Schreibt den Text aus der Antwort des Servers nach AGroup und meldet die Korrekturen
    /// AFixes.</summary>
    procedure Fixed(const AGroup: string; const AFixes: TArray<TAtlasGroupOrderFinding>; const AAnswer: string);
  public
    /// <summary>Merkt die Dienste der IDE.</summary>
    constructor Create(const AServices: TAtlasGroupOrderServices);
    /// <summary>Prüft die geöffnete Projektgruppe; ADone (optional) bekommt die Zahl der Verstöße (Reihenfolge und
    /// Zyklen), -1 ohne Gruppe, ohne Server oder bei unlesbarer Gruppe. Der Aufrufer hält das Objekt bis dahin.
    /// </summary>
    procedure Check(AInteractive: Boolean; const ADone: TProc<Integer>); overload;
    /// <summary>Wie oben, ohne Rückmeldung der Zahl.</summary>
    procedure Check(AInteractive: Boolean); overload;
  end;

implementation

uses
  Atlas.IDE.Build.GroupOrder.Hosting.Texts;

const
  cArrow = ' → ';
  cListSeparator = ', ';
  cDifferenceSeparator = '; ';
  cDefinesKind = 'defines';
  cPlatformKind = 'platform';
  cDone = -1;

{ Hilfen }

/// <summary>Die Sätze zu einem Unterschied (bei Symbolen je Seite einer).</summary>
function DifferenceTexts(const AFinding: TAtlasOutputDirFinding; const ADifference: TAtlasOutputDirDifference):
  TArray<string>;
begin
  Result := nil;
  if ADifference.Kind = cDefinesKind then
  begin
    if Length(ADifference.OnlyA) > 0 then
    begin
      Result := Result + [TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.DiffDefines, [AFinding.NameA,
        string.Join(cListSeparator, ADifference.OnlyA)])];
    end;
    if Length(ADifference.OnlyB) > 0 then
    begin
      Result := Result + [TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.DiffDefines, [AFinding.NameB,
        string.Join(cListSeparator, ADifference.OnlyB)])];
    end;
  end
  else if ADifference.Kind = cPlatformKind then
  begin
    Result := [TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.DiffPlatform, [ADifference.ValueA,
      ADifference.ValueB])];
  end
  else
  begin
    Result := [TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.DiffSwitch, [ADifference.Name,
      ADifference.ValueA, ADifference.ValueB])];
  end;
end;

function OutputDirText(const AFinding: TAtlasOutputDirFinding): string;
var
  mDifference: TAtlasOutputDirDifference;
  mTexts: TArray<string>;
begin
  if AFinding.SharedFile then
  begin
    Result := TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.OutputFile, [AFinding.NameA, AFinding.TargetsA,
      AFinding.NameB, AFinding.TargetsB, AFinding.Target]);
    Exit;
  end;
  mTexts := nil;
  for mDifference in AFinding.Differences do
  begin
    mTexts := mTexts + DifferenceTexts(AFinding, mDifference);
  end;
  Result := TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.OutputDcu, [AFinding.NameA, AFinding.TargetsA,
    AFinding.NameB, AFinding.TargetsB, AFinding.Target, string.Join(cDifferenceSeparator, mTexts)]);
end;

procedure Finish(const ADone: TProc<Integer>; ACount: Integer);
begin
  if Assigned(ADone) then
  begin
    ADone(ACount);
  end;
end;

{ TAtlasGroupOrderService }

constructor TAtlasGroupOrderService.Create(const AServices: TAtlasGroupOrderServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TAtlasGroupOrderService.ReportOutputDirs(const AAnswer: string): Integer;
var
  mFinding: TAtlasOutputDirFinding;
  mFindings: TArray<TAtlasOutputDirFinding>;
begin
  mFindings := FServices.Logic.ReadOutputDirs(AAnswer);
  for mFinding in mFindings do
  begin
    FServices.Message(OutputDirText(mFinding));
  end;
  Result := Length(mFindings);
end;

function TAtlasGroupOrderService.CheckArguments(const AGroup: string): string;
begin
  Result := FServices.Logic.CheckArguments(AGroup, Assigned(FServices.OutputDirs) and FServices.OutputDirs());
end;

procedure TAtlasGroupOrderService.Report(const AFinding: TAtlasGroupOrderFinding);
begin
  if AFinding.Kind = TAtlasGroupOrderKind.WrongOrder then
  begin
    FServices.Message(TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.WrongOrder, [AFinding.ProjectName,
      AFinding.PackageName, AFinding.PackageInclude, AFinding.PackageName, AFinding.ProjectName]));
  end
  else
  begin
    FServices.Message(TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.Cycle,
      [string.Join(cArrow, AFinding.Cycle)]));
  end;
end;

procedure TAtlasGroupOrderService.Answered(const AGroup: string; AInteractive: Boolean; const AAnswer: string;
  const ADone: TProc<Integer>);
var
  mFindings: TArray<TAtlasGroupOrderFinding>;
  mFinding: TAtlasGroupOrderFinding;
  mOutput: Integer;
begin
  if not FServices.Logic.Read(AAnswer, mFindings) then
  begin
    FServices.Message(TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.Unreadable, [ExtractFileName(AGroup)]));
    Finish(ADone, cDone);
    Exit;
  end;
  for mFinding in mFindings do
  begin
    Report(mFinding);
  end;
  mOutput := ReportOutputDirs(AAnswer);
  if AInteractive and (Length(mFindings) + mOutput = 0) then
  begin
    FServices.Message(TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.Clean, [ExtractFileName(AGroup)]));
  end;
  if AInteractive and (Length(mFindings) > 0) then
  begin
    FServices.Defer(
      procedure
      begin
        OfferFixes(AGroup, mFindings);
      end);
  end;
  Finish(ADone, Length(mFindings) + mOutput);
end;

procedure TAtlasGroupOrderService.OfferFixes(const AGroup: string;
  const AFindings: TArray<TAtlasGroupOrderFinding>);
var
  mFinding: TAtlasGroupOrderFinding;
  mFixes: TArray<TAtlasGroupOrderFinding>;
  mGroup: string;
begin
  mGroup := ExtractFileName(AGroup);
  mFixes := nil;
  for mFinding in AFindings do
  begin
    if (mFinding.Kind = TAtlasGroupOrderKind.WrongOrder) and
      FServices.Confirm(TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.AskFix, [mFinding.ProjectName,
      mFinding.PackageName, mGroup, mFinding.PackageName, mFinding.ProjectName])) then
    begin
      mFixes := mFixes + [mFinding];
    end;
  end;
  if Length(mFixes) > 0 then
  begin
    if not FServices.Run(FServices.Logic.FixArguments(AGroup, mFixes),
      procedure(AAnswer: string)
      begin
        Fixed(AGroup, mFixes, AAnswer);
      end) then
    begin
      FServices.Message(TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.FixFailed, [AGroup]));
    end;
  end;
end;

procedure TAtlasGroupOrderService.Fixed(const AGroup: string; const AFixes: TArray<TAtlasGroupOrderFinding>;
  const AAnswer: string);
var
  mText: string;
  mFix: TAtlasGroupOrderFinding;
begin
  mText := FServices.Logic.FixedText(AAnswer);
  if (mText = '') or not FServices.WriteText(AGroup, mText) then
  begin
    FServices.Message(TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.FixFailed, [AGroup]));
    Exit;
  end;
  for mFix in AFixes do
  begin
    FServices.Message(TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.Fixed, [ExtractFileName(AGroup),
      mFix.ProjectName, mFix.PackageName]));
  end;
end;

procedure TAtlasGroupOrderService.Check(AInteractive: Boolean);
begin
  Check(AInteractive, nil);
end;

procedure TAtlasGroupOrderService.Check(AInteractive: Boolean; const ADone: TProc<Integer>);
var
  mGroup: string;
begin
  // Die Gruppe gehört zu dieser Prüfung und geht bis zum Schreiben mit: Bis zur Antwort kann eine andere offen sein.
  mGroup := FServices.GroupFile();
  if mGroup = '' then
  begin
    if AInteractive then
    begin
      FServices.Message(TAtlasGroupOrderTexts.Text(TAtlasGroupOrderTextId.NoGroup));
    end;
    Finish(ADone, cDone);
    Exit;
  end;
  if not FServices.Run(CheckArguments(mGroup),
    procedure(AAnswer: string)
    begin
      Answered(mGroup, AInteractive, AAnswer, ADone);
    end) then
  begin
    if AInteractive then
    begin
      FServices.Message(TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.NoServer, [ExtractFileName(mGroup)]));
    end;
    Finish(ADone, cDone);
  end;
end;

end.
