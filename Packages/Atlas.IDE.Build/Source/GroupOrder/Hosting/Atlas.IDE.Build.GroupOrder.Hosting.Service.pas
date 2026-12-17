/// <summary>Prüfung der Kompilierreihenfolge einer Projektgruppe: Verstöße vom Server ins Meldungsfenster, auf Befehl
/// mit Korrektur in der .groupproj.</summary>
/// <remarks>
/// Prüfung der Kompilierreihenfolge einer Projektgruppe (#557): fragt den Server (atlas.server.groupOrder) nach den
/// Verstößen der geöffneten Gruppe und schreibt sie als Zeilen in die Gruppe Atlas des Meldungsfensters (Reihenfolge
/// und Zyklen mit Weg). Auf Befehl (AInteractive) bietet sie je falscher Reihenfolge die Korrektur an: die
/// Abhängigkeit in der .groupproj eintragen; die IDE baut dann zuerst das Package. Vor einem Gruppen-Build nur die
/// Meldungen, ohne Rückfrage. Ohne Verstöße schweigt sie, auf Befehl meldet sie das Ergebnis. Nur im Hauptthread.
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
    FGroup: string;
    /// <summary>Argumente von atlas.server.groupOrder für die Gruppe; mit AApply die einzutragenden Korrekturen, sonst
    /// auf Wunsch mit Prüfung der Ausgabeordner.</summary>
    function Arguments(const AApply: string): string;
    /// <summary>Schreibt den Befund AFinding als Meldung (falsche Reihenfolge oder Zyklus mit Weg).</summary>
    procedure Report(const AFinding: TAtlasGroupOrderFinding);
    /// <summary>Meldet die Befunde zu den Ausgabeordnern aus AAnswer und gibt ihre Zahl zurück.</summary>
    function ReportOutputDirs(const AAnswer: string): Integer;
    /// <summary>Wertet die Antwort aus, meldet die Befunde und bietet auf Befehl (AInteractive) Korrekturen an; ADone
    /// erhält die Zahl der Befunde.</summary>
    procedure Answered(AInteractive: Boolean; const AAnswer: string; const ADone: TProc<Integer>);
    /// <summary>Fragt je falscher Reihenfolge, ob die Abhängigkeit eingetragen werden soll, und lässt den Server die
    /// gewählten eintragen.</summary>
    procedure OfferFixes(const AFindings: TArray<TAtlasGroupOrderFinding>);
    /// <summary>Meldet die eingetragenen Korrekturen AFixes mit dem Text aus der Antwort des Servers.</summary>
    procedure Fixed(const AFixes: TArray<TAtlasGroupOrderFinding>; const AAnswer: string);
  public
    /// <summary>Merkt die Dienste der IDE.</summary>
    constructor Create(const AServices: TAtlasGroupOrderServices);
    /// <summary>Prüft die geöffnete Projektgruppe; ADone (optional) bekommt die Zahl der Verstöße (Reihenfolge und
    /// Zyklen), -1 ohne Gruppe, ohne Server oder bei unlesbarer Gruppe. Der Aufrufer hält das Objekt bis dahin.
    /// </summary>
    procedure Check(AInteractive: Boolean; const ADone: TProc<Integer>); overload;
    /// <summary>Wie oben, ohne Rückmeldung der Zahl.</summary>
    procedure Check(AInteractive: Boolean); overload;
    /// <summary>Liest die Findings aus der Antwort des Servers; False, wenn sie keine Antwort der Prüfung ist.
    /// </summary>
    class function ReadAnswer(const AAnswer: string; out AFindings: TArray<TAtlasGroupOrderFinding>): Boolean; static;
    /// <summary>Liest die Befunde der Ausgabeordner (#562) aus der Antwort; leer ohne.</summary>
    class function ReadOutputDirs(const AAnswer: string): TArray<TAtlasOutputDirFinding>; static;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Build.GroupOrder.Hosting.Texts;

const
  cArrow = ' → ';
  cListSeparator = ', ';
  cDifferenceSeparator = '; ';
  cConfigSeparator = ', ';
  cSharedFileKind = 'sharedFile';
  cDefinesKind = 'defines';
  cPlatformKind = 'platform';
  cDone = -1;

{ Hilfen }

function ReadFinding(AItem: TJSONObject): TAtlasGroupOrderFinding;
begin
  Result := Default(TAtlasGroupOrderFinding);
  if TJsonRead.Text(AItem, 'kind') = 'cycle' then
  begin
    Result.Kind := TAtlasGroupOrderKind.Cycle;
  end;
  Result.ProjectName := TJsonRead.Text(AItem, 'projectName');
  Result.PackageName := TJsonRead.Text(AItem, 'packageName');
  Result.ProjectInclude := TJsonRead.Text(AItem, 'projectInclude');
  Result.PackageInclude := TJsonRead.Text(AItem, 'packageInclude');
  Result.Cycle := TJsonRead.Strings(AItem, 'cycle');
end;

function ReadDifference(AItem: TJSONObject): TAtlasOutputDirDifference;
begin
  Result := Default(TAtlasOutputDirDifference);
  Result.Kind := TJsonRead.Text(AItem, 'kind');
  Result.Name := TJsonRead.Text(AItem, 'name');
  Result.ValueA := TJsonRead.Text(AItem, 'valueA');
  Result.ValueB := TJsonRead.Text(AItem, 'valueB');
  Result.OnlyA := TJsonRead.Strings(AItem, 'onlyA');
  Result.OnlyB := TJsonRead.Strings(AItem, 'onlyB');
end;

function ReadOutputDir(AItem: TJSONObject): TAtlasOutputDirFinding;
var
  mSide: TJSONObject;
  mDifference: TJSONObject;
begin
  Result := Default(TAtlasOutputDirFinding);
  Result.SharedFile := TJsonRead.Text(AItem, 'kind') = cSharedFileKind;
  Result.Target := TJsonRead.Text(AItem, 'target');
  mSide := TJsonRead.Obj(AItem, 'a');
  Result.NameA := TJsonRead.Text(mSide, 'projectName');
  Result.TargetsA := TJsonRead.Text(mSide, 'config') + cConfigSeparator + TJsonRead.Text(mSide, 'platform');
  mSide := TJsonRead.Obj(AItem, 'b');
  Result.NameB := TJsonRead.Text(mSide, 'projectName');
  Result.TargetsB := TJsonRead.Text(mSide, 'config') + cConfigSeparator + TJsonRead.Text(mSide, 'platform');
  for mDifference in TJsonRead.Objects(AItem, 'differences') do
  begin
    Result.Differences := Result.Differences + [ReadDifference(mDifference)];
  end;
end;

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

class function TAtlasGroupOrderService.ReadAnswer(const AAnswer: string;
  out AFindings: TArray<TAtlasGroupOrderFinding>): Boolean;
var
  mRoot: TJSONObject;
  mItem: TJSONObject;
begin
  AFindings := nil;
  mRoot := TJsonRead.ParseObject(AAnswer);
  Result := mRoot <> nil;
  if Result then
  begin
    try
      Result := TJsonRead.Value(mRoot, 'findings') is TJSONArray;
      for mItem in TJsonRead.Objects(mRoot, 'findings') do
      begin
        AFindings := AFindings + [ReadFinding(mItem)];
      end;
    finally
      mRoot.Free;
    end;
  end;
end;

class function TAtlasGroupOrderService.ReadOutputDirs(const AAnswer: string): TArray<TAtlasOutputDirFinding>;
var
  mRoot: TJSONObject;
  mItem: TJSONObject;
begin
  Result := nil;
  mRoot := TJsonRead.ParseObject(AAnswer);
  if mRoot <> nil then
  begin
    try
      for mItem in TJsonRead.Objects(mRoot, 'outputDirs') do
      begin
        Result := Result + [ReadOutputDir(mItem)];
      end;
    finally
      mRoot.Free;
    end;
  end;
end;

function TAtlasGroupOrderService.ReportOutputDirs(const AAnswer: string): Integer;
var
  mFinding: TAtlasOutputDirFinding;
  mFindings: TArray<TAtlasOutputDirFinding>;
begin
  mFindings := ReadOutputDirs(AAnswer);
  for mFinding in mFindings do
  begin
    FServices.Message(OutputDirText(mFinding));
  end;
  Result := Length(mFindings);
end;

function TAtlasGroupOrderService.Arguments(const AApply: string): string;
begin
  Result := '[{"groupFile":' + TJsonText.Quote(FGroup);
  if (AApply = '') and Assigned(FServices.OutputDirs) and FServices.OutputDirs() then
  begin
    Result := Result + ',"outputDirs":true';
  end;
  if AApply <> '' then
  begin
    Result := Result + ',"apply":[' + AApply + ']';
  end;
  Result := Result + '}]';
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

procedure TAtlasGroupOrderService.Answered(AInteractive: Boolean; const AAnswer: string;
  const ADone: TProc<Integer>);
var
  mFindings: TArray<TAtlasGroupOrderFinding>;
  mFinding: TAtlasGroupOrderFinding;
  mOutput: Integer;
begin
  if not ReadAnswer(AAnswer, mFindings) then
  begin
    FServices.Message(TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.Unreadable, [ExtractFileName(FGroup)]));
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
    FServices.Message(TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.Clean, [ExtractFileName(FGroup)]));
  end;
  if AInteractive and (Length(mFindings) > 0) then
  begin
    FServices.Defer(
      procedure
      begin
        OfferFixes(mFindings);
      end);
  end;
  Finish(ADone, Length(mFindings) + mOutput);
end;

procedure TAtlasGroupOrderService.OfferFixes(const AFindings: TArray<TAtlasGroupOrderFinding>);
var
  mFinding: TAtlasGroupOrderFinding;
  mFixes: TArray<TAtlasGroupOrderFinding>;
  mApply: TArray<string>;
  mGroup: string;
begin
  mGroup := ExtractFileName(FGroup);
  mFixes := nil;
  mApply := nil;
  for mFinding in AFindings do
  begin
    if (mFinding.Kind = TAtlasGroupOrderKind.WrongOrder) and
      FServices.Confirm(TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.AskFix, [mFinding.ProjectName,
      mFinding.PackageName, mGroup, mFinding.PackageName, mFinding.ProjectName])) then
    begin
      mFixes := mFixes + [mFinding];
      mApply := mApply + ['{"project":' + TJsonText.Quote(mFinding.ProjectInclude) + ',"dependency":' +
        TJsonText.Quote(mFinding.PackageInclude) + '}'];
    end;
  end;
  if Length(mFixes) > 0 then
  begin
    if not FServices.Run(Arguments(string.Join(',', mApply)),
      procedure(AAnswer: string)
      begin
        Fixed(mFixes, AAnswer);
      end) then
    begin
      FServices.Message(TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.FixFailed, [FGroup]));
    end;
  end;
end;

procedure TAtlasGroupOrderService.Fixed(const AFixes: TArray<TAtlasGroupOrderFinding>; const AAnswer: string);
var
  mRoot: TJSONObject;
  mText: string;
  mFix: TAtlasGroupOrderFinding;
begin
  mText := '';
  mRoot := TJsonRead.ParseObject(AAnswer);
  if mRoot <> nil then
  begin
    try
      mText := TJsonRead.Text(mRoot, 'fixedText');
    finally
      mRoot.Free;
    end;
  end;
  if (mText = '') or not FServices.WriteText(FGroup, mText) then
  begin
    FServices.Message(TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.FixFailed, [FGroup]));
    Exit;
  end;
  for mFix in AFixes do
  begin
    FServices.Message(TAtlasGroupOrderTexts.Fmt(TAtlasGroupOrderTextId.Fixed, [ExtractFileName(FGroup),
      mFix.ProjectName, mFix.PackageName]));
  end;
end;

procedure TAtlasGroupOrderService.Check(AInteractive: Boolean);
begin
  Check(AInteractive, nil);
end;

procedure TAtlasGroupOrderService.Check(AInteractive: Boolean; const ADone: TProc<Integer>);
begin
  FGroup := FServices.GroupFile();
  if FGroup = '' then
  begin
    if AInteractive then
    begin
      FServices.Message(TAtlasGroupOrderTexts.Text(TAtlasGroupOrderTextId.NoGroup));
    end;
    Finish(ADone, cDone);
    Exit;
  end;
  if not FServices.Run(Arguments(''),
    procedure(AAnswer: string)
    begin
      Answered(AInteractive, AAnswer, ADone);
    end) then
  begin
    Finish(ADone, cDone);
  end;
end;

end.
