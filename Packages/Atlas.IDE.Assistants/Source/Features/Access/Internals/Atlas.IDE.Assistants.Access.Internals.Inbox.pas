/// <summary>Eingang des Plugins für Aufträge des MCP-Servers: übernehmen durch Umbenennen und antworten, ohne Open
/// Tools API.</summary>
/// <remarks>
/// Der Server legt je Auftrag &lt;id&gt;.json in einen Ordner (Bearbeiten: Internals.EditInbox, Bauen: BuildInbox,
/// Debuggen: DebugInbox, Rückfragen: Questions); das Plugin übernimmt ihn durch Umbenennen in &lt;id&gt;.taken
/// (wer das Umbenennen gewinnt, hat ihn; der Server zieht ihn nach seiner Frist sonst zurück) und antwortet mit
/// &lt;id&gt;.result.json. Hier steht, was alle Eingänge gleich tun: wartende Aufträge finden, übernehmen und die
/// Antwort schreiben. Was im Auftrag und in der Antwort steht, regeln die Eingänge selbst.</remarks>
unit Atlas.IDE.Assistants.Access.Internals.Inbox;

interface

uses
  System.SysUtils;

type
  TAtlasFileInbox = class
  public const
    cRequestExtension = '.json';
    cTakenExtension = '.taken';
    cResultSuffix = '.result.json';
  public
    /// <summary>Wartende Aufträge in AFolder (ohne .tmp, .taken und Ergebnisse) in der Reihenfolge ihres Eingangs
    /// (Zeit der Datei, bei gleicher Zeit Name; der Name allein ist eine GUID); leer ohne Ordner.</summary>
    class function Pending(const AFolder: string): TArray<string>; static;
    /// <summary>Übernimmt den Auftrag AFileName (Umbenennen in .taken) und liest seinen Text; AId ist der Name
    /// ohne Endung. False, wenn ihn schon jemand hat; unlesbar ergibt True mit leerem AText.</summary>
    class function Claim(const AFileName: string; out AId, AText: string): Boolean; static;
    /// <summary>Antwort AText als AId.result.json in AFolder (erst daneben, dann umbenennen) und den übernommenen
    /// Auftrag löschen.</summary>
    class procedure Answer(const AFolder, AId, AText: string); static;
  end;

implementation

uses
{$IFDEF MSWINDOWS}
  Winapi.Windows,
{$ENDIF}
  System.Classes,
  System.IOUtils,
  System.Generics.Collections;

/// <summary>AFiles nach der Zeit der Datei geordnet, bei gleicher Zeit nach Namen. Eine inzwischen übernommene Datei
/// hat keine Zeit und steht vorn; ihr Claim scheitert ohnehin.</summary>
function ByArrival(const AFiles: TArray<string>): TArray<string>;
var
  mKeys: TArray<string>;
  mTime: TDateTime;
  mIndex: Integer;
begin
  Result := Copy(AFiles);
  SetLength(mKeys, Length(AFiles));
  for mIndex := 0 to High(AFiles) do
  begin
    if not FileAge(AFiles[mIndex], mTime) then
    begin
      mTime := 0;
    end;
    // Gleich lange Zeitangaben ordnen sich als Text wie die Zeiten.
    mKeys[mIndex] := FormatDateTime('yyyymmddhhnnsszzz', mTime) + AFiles[mIndex];
  end;
  TArray.Sort<string>(mKeys);
  for mIndex := 0 to High(mKeys) do
  begin
    Result[mIndex] := Copy(mKeys[mIndex], Length('yyyymmddhhnnsszzz') + 1, MaxInt);
  end;
end;

{ TAtlasFileInbox }

class function TAtlasFileInbox.Pending(const AFolder: string): TArray<string>;
var
  mName: string;
  mFound: TList<string>;
begin
  Result := nil;
  if not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;
  mFound := TList<string>.Create;
  try
    for mName in TDirectory.GetFiles(AFolder, '*' + cRequestExtension) do
    begin
      if mName.EndsWith(cRequestExtension, True) and not mName.EndsWith(cResultSuffix, True) then
      begin
        mFound.Add(mName);
      end;
    end;
    Result := ByArrival(mFound.ToArray);
  finally
    mFound.Free;
  end;
end;

class function TAtlasFileInbox.Claim(const AFileName: string; out AId, AText: string): Boolean;
var
  mTaken: string;
begin
  AId := ChangeFileExt(ExtractFileName(AFileName), '');
  AText := '';
  mTaken := ChangeFileExt(AFileName, cTakenExtension);
  // Umbenennen ist der Zuschlag: Hat der MCP-Server inzwischen zurückgezogen, schlägt es fehl.
  Result := RenameFile(AFileName, mTaken);
  if not Result then
  begin
    Exit;
  end;
  try
    AText := TFile.ReadAllText(mTaken, TEncoding.UTF8);
  except
    // Nicht lesbar (gesperrt, verschwunden, kein UTF-8): der Auftrag gilt als leer und wird mit Fehler beantwortet.
    on EInOutError do
      AText := '';
    on EFileStreamError do
      AText := '';
    on EEncodingError do
      AText := '';
  end;
end;

class procedure TAtlasFileInbox.Answer(const AFolder, AId, AText: string);
var
  mTarget, mTemporary, mTaken: string;
begin
  mTarget := TPath.Combine(AFolder, AId + cResultSuffix);
  mTemporary := mTarget + '.tmp';
  TFile.WriteAllText(mTemporary, AText, TEncoding.UTF8);
  if FileExists(mTarget) then
  begin
    TFile.Delete(mTarget);
  end;
  TFile.Move(mTemporary, mTarget);
  mTaken := TPath.Combine(AFolder, AId + cTakenExtension);
  if FileExists(mTaken) then
  begin
    TFile.Delete(mTaken);
  end;
end;

end.
