/// <summary>Antworten des Servers und Compilermeldungen von „Was hat den Build kaputt gemacht?“ auswerten.</summary>
/// <remarks>
/// „Was hat den Build kaputt gemacht?“ (#555), Rechnung ohne IDE und ohne Zustand: die Dateien mit Fehlern aus den
/// Meldungen eines Compilerlaufs, die Änderungen aus der Antwort von atlas.server.buildSnapshots (Dateien mit Fehlern
/// zuerst) und die Kurzliste für die Meldung. Den Ablauf hält Atlas.IDE.Build.Snapshots.Providers.Service.</remarks>
unit Atlas.IDE.Build.Snapshots.Internals.Answers;

interface

uses
  System.JSON,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Snapshots.Contract;

type
  /// <summary>Rechnung über Meldungen und Antworten; ohne eigenen Zustand.</summary>
  TAtlasSnapshotAnswers = class
  public
    /// <summary>Pfade der Dateien mit Fehlern oder fatalen Fehlern.</summary>
    class function ErrorFiles(const AMessages: TArray<TAtlasCompilerMessage>): TArray<string>; static;
    /// <summary>Änderungen aus der Antwort des Servers: Dateien mit Fehlern zuerst, sonst nach Pfad.</summary>
    class function ReadChanges(AAnswer: TJSONObject; const AErrorFiles: TArray<string>):
      TArray<TAtlasSnapshotChange>; static;
    /// <summary>Kurzliste für die Meldung: Namen ohne Ordner, Fehler markiert, höchstens ACount, Rest als Zahl.
    /// </summary>
    class function Summary(const AChanges: TArray<TAtlasSnapshotChange>; ACount: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.IDE.Build.Snapshots.Internals.Texts;

const
  cListSeparator = ', ';

function KindOf(const AName: string): TAtlasSnapshotKind;
begin
  if SameText(AName, 'added') then
  begin
    Result := TAtlasSnapshotKind.Added;
  end
  else if SameText(AName, 'removed') then
  begin
    Result := TAtlasSnapshotKind.Removed;
  end
  else
  begin
    Result := TAtlasSnapshotKind.Changed;
  end;
end;

function IsErrorFile(const AFile: string; const AErrors: TArray<string>): Boolean;
var
  mError: string;
begin
  Result := False;
  for mError in AErrors do
  begin
    if TPathKeys.Same(AFile, mError) then
    begin
      Result := True;
      Break;
    end;
  end;
end;

{ TAtlasSnapshotAnswers }

class function TAtlasSnapshotAnswers.ErrorFiles(const AMessages: TArray<TAtlasCompilerMessage>): TArray<string>;
var
  mMessage: TAtlasCompilerMessage;
begin
  Result := nil;
  for mMessage in AMessages do
  begin
    if (mMessage.Severity in [TAtlasCompilerSeverity.Error, TAtlasCompilerSeverity.Fatal]) and
      (mMessage.FileName <> '') and not IsErrorFile(mMessage.FileName, Result) then
    begin
      Result := Result + [mMessage.FileName];
    end;
  end;
end;

class function TAtlasSnapshotAnswers.ReadChanges(AAnswer: TJSONObject; const AErrorFiles: TArray<string>):
  TArray<TAtlasSnapshotChange>;
var
  mItem: TJSONObject;
  mChange: TAtlasSnapshotChange;
  mWithError, mOthers: TArray<TAtlasSnapshotChange>;
begin
  mWithError := nil;
  mOthers := nil;
  // Der Server liefert nach Pfad geordnet; die Reihenfolge bleibt in beiden Gruppen.
  for mItem in TJsonRead.Objects(AAnswer, 'changes') do
  begin
    mChange.Kind := KindOf(TJsonRead.Text(mItem, 'kind'));
    mChange.FileName := TJsonRead.Text(mItem, 'file');
    mChange.HasError := IsErrorFile(mChange.FileName, AErrorFiles);
    if mChange.HasError then
    begin
      mWithError := mWithError + [mChange];
    end
    else
    begin
      mOthers := mOthers + [mChange];
    end;
  end;
  Result := mWithError + mOthers;
end;

class function TAtlasSnapshotAnswers.Summary(const AChanges: TArray<TAtlasSnapshotChange>; ACount: Integer): string;
var
  mNames: TArray<string>;
  mIndex: Integer;
  mName: string;
begin
  mNames := nil;
  for mIndex := 0 to Length(AChanges) - 1 do
  begin
    if mIndex >= ACount then
    begin
      mNames := mNames + [TAtlasSnapshotMessages.Fmt(TAtlasSnapshotMessageId.More, [Length(AChanges) - ACount])];
      Break;
    end;
    mName := ExtractFileName(StringReplace(AChanges[mIndex].FileName, '/', '\', [rfReplaceAll]));
    if AChanges[mIndex].HasError then
    begin
      mName := mName + ' (' + TAtlasSnapshotMessages.Text(TAtlasSnapshotMessageId.ErrorMark) + ')';
    end;
    mNames := mNames + [mName];
  end;
  Result := string.Join(cListSeparator, mNames);
end;

end.
