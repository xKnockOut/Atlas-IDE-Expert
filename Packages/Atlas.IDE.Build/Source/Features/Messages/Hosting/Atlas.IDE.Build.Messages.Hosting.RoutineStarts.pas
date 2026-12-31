/// <summary>Anfang der Routine zu einer Zeile, für den Vergleich der Folgefehler.</summary>
/// <remarks>
/// Anfang der Routine zu einer Zeile (#560), ohne VCL und Open Tools API. Der Folgefehler-Vergleich
/// (Atlas.IDE.Build.Framework.BuildReport.Internals.FollowUps) braucht nur, ob zwei Zeilen in derselben Routine liegen.
/// Als Anfang einer Routine gilt eine Zeile, die ohne Einrückung mit procedure, function, constructor, destructor,
/// operator oder class (procedure, function, constructor, destructor, operator) beginnt, wie Delphi sie schreibt und
/// die IDE formatiert; verschachtelte Routinen sind eingerückt und gehören zur äußeren. Eine Datei liest der Cache
/// einmal.
/// </remarks>
unit Atlas.IDE.Build.Messages.Hosting.RoutineStarts;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Build.Framework.BuildReport.Contract;

type
  TAtlasRoutineStarts = class
  private
    FReadText: TAtlasRoutineText;
    FStarts: TDictionary<string, TArray<Integer>>;
    /// <summary>Zeilen der Routinenanfänge in AFileName, aufsteigend; einmal gelesen und dann gemerkt.</summary>
    function StartsOf(const AFileName: string): TArray<Integer>;
  public
    /// <summary>AReadText liefert den Text einer Datei, wie der Compiler ihn sah.</summary>
    constructor Create(const AReadText: TAtlasRoutineText);
    destructor Destroy; override;
    /// <summary>Zeile (1-basiert), in der die Routine beginnt, die Zeile ALine von AFileName enthält; 0, wenn davor
    /// keine Routine beginnt oder die Datei fehlt.</summary>
    function StartOf(const AFileName: string; ALine: Integer): Integer;
    /// <summary>Zeilen (1-basiert, aufsteigend), in denen eine Routine beginnt.</summary>
    class function Scan(const AText: string): TArray<Integer>; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.PathKeys;

function BeginsRoutine(const ALine: string): Boolean;
var
  mText: string;
begin
  Result := False;
  if (ALine = '') or (ALine[1] = ' ') or (ALine[1] = #9) then
  begin
    Exit;
  end;
  mText := ALine;
  if StartsText('class ', mText) then
  begin
    mText := Copy(mText, Length('class ') + 1, MaxInt);
  end;
  Result := StartsText('procedure ', mText) or StartsText('function ', mText) or StartsText('constructor ', mText) or
    StartsText('destructor ', mText) or StartsText('operator ', mText);
end;

{ TAtlasRoutineStarts }

constructor TAtlasRoutineStarts.Create(const AReadText: TAtlasRoutineText);
begin
  inherited Create;
  FReadText := AReadText;
  FStarts := TDictionary<string, TArray<Integer>>.Create;
end;

destructor TAtlasRoutineStarts.Destroy;
begin
  FStarts.Free;
  inherited;
end;

class function TAtlasRoutineStarts.Scan(const AText: string): TArray<Integer>;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  Result := nil;
  mLines := AText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
  for mIndex := 0 to High(mLines) do
  begin
    if BeginsRoutine(mLines[mIndex]) then
    begin
      Result := Result + [mIndex + 1];
    end;
  end;
end;

function TAtlasRoutineStarts.StartsOf(const AFileName: string): TArray<Integer>;
var
  mKey: string;
  mText: string;
begin
  mKey := TPathKeys.KeyOf(AFileName);
  if FStarts.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  mText := '';
  if Assigned(FReadText) and (AFileName <> '') then
  begin
    mText := FReadText(AFileName);
  end;
  Result := Scan(mText);
  FStarts.AddOrSetValue(mKey, Result);
end;

function TAtlasRoutineStarts.StartOf(const AFileName: string; ALine: Integer): Integer;
var
  mStart: Integer;
begin
  Result := 0;
  for mStart in StartsOf(AFileName) do
  begin
    if mStart <= ALine then
    begin
      Result := mStart;
    end;
  end;
end;

end.
