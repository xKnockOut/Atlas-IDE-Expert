/// <summary>Leck- und Absturzberichte im Editor ohne VCL und Open Tools API: Argumente und Antwort der
/// Serverbefehle.</summary>
/// <remarks>
/// Leck- und Absturzberichte im Editor (#74), ohne VCL und Open Tools API: Argumente für die Befehle
/// atlas.server.runtimeReport und .clear und die Antwort als Records. Der Server löst den Bericht auf und hängt
/// die Diagnosen an; das Plugin zeigt die Stapel in der Meldungsansicht mit anklickbaren Zeilen.
///
/// Antwort des Servers (Lsp.Adapters.RuntimeReport):
///   { kind: "leaks" | "crash" | "none", source, title, mapStatus, map, diagnostics,
///     crash?: {exceptionClass, message, address, module},
///     groups?: [{name, kind, count, size, site, frames}], threads?: [{name, crashed, site, frames}] }
///   frame = {address, module, unit, routine, line, uri?, file?}</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.RuntimeReport;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Debugger.Debug.Contract.RuntimeReport;

type
  /// <summary>Anfragen, von denen nur die letzte eine Antwort bekommt.</summary>
  IAtlasNewestRequest = interface
    ['{4D540346-0AF3-4671-AC78-B839893C45C8}']
    /// <summary>Nummer der letzten Anfrage; 0 ohne.</summary>
    function Last: Integer;
    /// <summary>Empfänger für die Antwort auf eine neue Anfrage: ruft ADone nur, solange danach keine weitere gestellt
    /// ist. Nur im Hauptthread.</summary>
    function Answer(const ADone: TProc<string>): TProc<string>;
  end;

  /// <summary>Zählt die Anfragen. Jeder Empfänger hält den Zähler, eine späte Antwort findet ihn deshalb auch nach
  /// dem Ende der Logik noch vor.</summary>
  TAtlasNewestRequest = class(TInterfacedObject, IAtlasNewestRequest)
  private
    /// <summary>Nummer der letzten Anfrage.</summary>
    FLast: Integer;
  public
    /// <inheritdoc/>
    function Last: Integer;
    /// <inheritdoc/>
    function Answer(const ADone: TProc<string>): TProc<string>;
  end;

  /// <summary>Argumente der Serverbefehle und Lesen der Antwort.</summary>
  TAtlasRuntimeReports = class
  public
    /// <summary>[uri, {text}] für den Bericht AText zum Projekt AProject.</summary>
    class function ArgumentsJson(const AProject, AText: string): string; static;
    /// <summary>[uri] zum Leeren.</summary>
    class function ClearArgumentsJson(const AProject: string): string; static;
    /// <summary>Antwort des Servers; False bei unlesbarer Antwort.</summary>
    class function FromJson(const AJson: string; out AReport: TAtlasRuntimeReport): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.Plugin.Lsp.Uris;

const
  cMapNames: array[TAtlasRuntimeMapStatus] of string = ('none', 'missing', 'unchecked', 'matches', '');
  cKindNames: array[TAtlasRuntimeReportKind] of string = ('none', 'leaks', 'crash');

{ Lesen }

function MapStatusOf(const AName: string): TAtlasRuntimeMapStatus;
var
  mStatus: TAtlasRuntimeMapStatus;
begin
  for mStatus := Low(TAtlasRuntimeMapStatus) to High(TAtlasRuntimeMapStatus) do
  begin
    if (cMapNames[mStatus] <> '') and SameText(AName, cMapNames[mStatus]) then
    begin
      Exit(mStatus);
    end;
  end;
  // entryPointDiffers, codeSizeDiffers
  Result := TAtlasRuntimeMapStatus.Differs;
  if AName = '' then
  begin
    Result := TAtlasRuntimeMapStatus.None;
  end;
end;

function KindOf(const AName: string): TAtlasRuntimeReportKind;
var
  mKind: TAtlasRuntimeReportKind;
begin
  for mKind := Low(TAtlasRuntimeReportKind) to High(TAtlasRuntimeReportKind) do
  begin
    if SameText(AName, cKindNames[mKind]) then
    begin
      Exit(mKind);
    end;
  end;
  Result := TAtlasRuntimeReportKind.None;
end;

function FrameOf(AObject: TJSONObject): TAtlasRuntimeFrame;
begin
  Result := Default(TAtlasRuntimeFrame);
  Result.Address := TJsonRead.Text(AObject, 'address');
  Result.Module := TJsonRead.Text(AObject, 'module');
  Result.UnitName := TJsonRead.Text(AObject, 'unit');
  Result.Routine := TJsonRead.Text(AObject, 'routine');
  Result.Line := TJsonRead.IntOr(AObject, 'line', 0);
  Result.FileName := TJsonRead.Text(AObject, 'file');
end;

function StackOf(AObject: TJSONObject): TAtlasRuntimeStack;
var
  mFrames: TJSONArray;
  mItem: TJSONValue;
begin
  Result := Default(TAtlasRuntimeStack);
  Result.Name := TJsonRead.Text(AObject, 'name');
  Result.LeakKind := TJsonRead.Text(AObject, 'kind');
  Result.Count := TJsonRead.IntOr(AObject, 'count', 0);
  Result.Size := TJsonRead.Int64Or(AObject, 'size', 0);
  Result.Crashed := TJsonRead.Flag(AObject, 'crashed');
  Result.Site := TJsonRead.IntOr(AObject, 'site', -1);
  mFrames := TJsonRead.Items(AObject, 'frames');
  if mFrames <> nil then
  begin
    for mItem in mFrames do
    begin
      if mItem is TJSONObject then
      begin
        Result.Frames := Result.Frames + [FrameOf(TJSONObject(mItem))];
      end;
    end;
  end;
  if Result.Site >= Length(Result.Frames) then
  begin
    Result.Site := -1;
  end;
end;

function StacksOf(AItems: TJSONArray): TArray<TAtlasRuntimeStack>;
var
  mItem: TJSONValue;
begin
  Result := nil;
  if AItems = nil then
  begin
    Exit;
  end;
  for mItem in AItems do
  begin
    if mItem is TJSONObject then
    begin
      Result := Result + [StackOf(TJSONObject(mItem))];
    end;
  end;
end;

{ TAtlasNewestRequest }

function TAtlasNewestRequest.Last: Integer;
begin
  Result := FLast;
end;

function TAtlasNewestRequest.Answer(const ADone: TProc<string>): TProc<string>;
var
  mSelf: IAtlasNewestRequest;
  mRequest: Integer;
begin
  Inc(FLast);
  mRequest := FLast;
  mSelf := Self;
  Result :=
    procedure(AAnswer: string)
    begin
      if mRequest = mSelf.Last then
      begin
        ADone(AAnswer);
      end;
    end;
end;

{ TAtlasRuntimeReports }

class function TAtlasRuntimeReports.ArgumentsJson(const AProject, AText: string): string;
var
  mArguments: TJSONArray;
  mOptions: TJSONObject;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(TLspUris.FromPath(AProject));
    mOptions := TJSONObject.Create;
    mOptions.AddPair('text', AText);
    mArguments.AddElement(mOptions);
    Result := mArguments.ToJSON;
  finally
    mArguments.Free;
  end;
end;

class function TAtlasRuntimeReports.ClearArgumentsJson(const AProject: string): string;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(TLspUris.FromPath(AProject));
    Result := mArguments.ToJSON;
  finally
    mArguments.Free;
  end;
end;

class function TAtlasRuntimeReports.FromJson(const AJson: string; out AReport: TAtlasRuntimeReport): Boolean;
var
  mRoot, mCrash: TJSONObject;
begin
  AReport := Default(TAtlasRuntimeReport);
  mRoot := TJsonRead.ParseObject(AJson);
  Result := (mRoot <> nil) and (TJsonRead.Value(mRoot, 'kind') <> nil);
  if not Result then
  begin
    mRoot.Free;
    Exit;
  end;
  try
    AReport.Kind := KindOf(TJsonRead.Text(mRoot, 'kind'));
    AReport.Source := TJsonRead.Text(mRoot, 'source');
    AReport.Title := TJsonRead.Text(mRoot, 'title');
    AReport.MapStatus := MapStatusOf(TJsonRead.Text(mRoot, 'mapStatus'));
    AReport.MapName := TJsonRead.Text(mRoot, 'map');
    AReport.Diagnostics := TJsonRead.IntOr(mRoot, 'diagnostics', 0);
    mCrash := TJsonRead.Obj(mRoot, 'crash');
    AReport.ExceptionClass := TJsonRead.Text(mCrash, 'exceptionClass');
    AReport.ExceptionMessage := TJsonRead.Text(mCrash, 'message');
    AReport.Address := TJsonRead.Text(mCrash, 'address');
    AReport.Module := TJsonRead.Text(mCrash, 'module');
    if AReport.Kind = TAtlasRuntimeReportKind.Crash then
    begin
      AReport.Stacks := StacksOf(TJsonRead.Items(mRoot, 'threads'));
    end
    else
    begin
      AReport.Stacks := StacksOf(TJsonRead.Items(mRoot, 'groups'));
    end;
  finally
    mRoot.Free;
  end;
end;

end.
