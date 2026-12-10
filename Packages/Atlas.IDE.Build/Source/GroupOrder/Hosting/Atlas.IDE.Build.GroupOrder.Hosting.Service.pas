unit Atlas.IDE.Build.GroupOrder.Hosting.Service;

// Prüfung der Kompilierreihenfolge einer Projektgruppe (#557): fragt den Server (atlas.server.groupOrder) nach den
// Verstößen der geöffneten Gruppe und schreibt sie als Zeilen in die Gruppe Atlas des Meldungsfensters (Reihenfolge
// und Zyklen mit Weg). Auf Befehl (AInteractive) bietet sie je falscher Reihenfolge die Korrektur an: die
// Abhängigkeit in der .groupproj eintragen; die IDE baut dann zuerst das Package. Vor einem Gruppen-Build nur die
// Meldungen, ohne Rückfrage. Ohne Verstöße schweigt sie, auf Befehl meldet sie das Ergebnis. Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.GroupOrder.Contract;

type
  TAtlasGroupOrderService = class
  private
    FServices: TAtlasGroupOrderServices;
    FGroup: string;
    function Arguments(const AApply: string): string;
    procedure Report(const AFinding: TAtlasGroupOrderFinding);
    procedure Answered(AInteractive: Boolean; const AAnswer: string; const ADone: TProc<Integer>);
    procedure OfferFixes(const AFindings: TArray<TAtlasGroupOrderFinding>);
    procedure Fixed(const AFixes: TArray<TAtlasGroupOrderFinding>; const AAnswer: string);
  public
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
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Build.GroupOrder.Hosting.Texts;

const
  cArrow = ' → ';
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

function TAtlasGroupOrderService.Arguments(const AApply: string): string;
begin
  Result := '[{"groupFile":' + TJsonText.Quote(FGroup);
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
  if AInteractive and (Length(mFindings) = 0) then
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
  Finish(ADone, Length(mFindings));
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
