/// <summary>Texte des Editors vor denen der Platte, für einen Lauf der Prüfung der Änderungen (#2585).</summary>
/// <remarks>
/// Host-Rolle Core: Die IDE schickt mit atlas.server.checkChanges die Texte ihrer ungespeicherten Dateien; dazu kommen
/// die offenen Dokumente des Servers. Beides gilt vor der Platte, der mitgeschickte Text vor dem offenen Dokument.
/// Behalten wird nur, was sich von der Datei unterscheidet: Für alles andere gelten Text und geänderte Zeilen wie bei
/// --check. Nach dem Erzeugen nur gelesen.</remarks>
unit Core.ChangesCheck.Buffers;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Checks.Contract.Changes,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Ungespeicherte Texte eines Laufs.</summary>
  TChangesBuffers = class
  private
    /// <summary>Text je Datei, Schlüssel aus KeyOf.</summary>
    FTexts: TDictionary<string, TChangesCheckText>;
    FUnsaved: TArray<string>;
    FEncodings: IFileEncodings;
    /// <summary>Nimmt die Texte AItems auf; ASeen: Dateien, für die schon ein Text galt.</summary>
    procedure Take(const AItems: TArray<TChangesCheckText>; ASeen: TDictionary<string, Boolean>);
  public
    /// <summary>ASent: mitgeschickte Texte, AOpen: offene Dokumente, AEncodings: Codepages je Ordner für die
    /// Dateien auf der Platte (nil = UTF-8).</summary>
    constructor Create(const ASent, AOpen: TArray<TChangesCheckText>; const AEncodings: IFileEncodings);
    destructor Destroy; override;
    /// <summary>Schlüssel zum Vergleich von Pfaden, ohne Groß-/Kleinschreibung.</summary>
    class function KeyOf(const AFileName: string): string; static;
    /// <summary>Text von AFileName aus dem Editor, sonst von der Platte; False, wenn die Datei nicht lesbar ist.
    /// </summary>
    function Read(const AFileName: string; out AText: string): Boolean;
    /// <summary>Weicht der Text im Editor von der Datei ab?</summary>
    function IsUnsaved(const AFileName: string): Boolean;
    /// <summary>Read für Regeln und Include-Dateien; nur gültig, solange es dieses Objekt gibt.</summary>
    function Reader: TProjectReadText;
    /// <summary>Dateien, deren Text im Editor abweicht, die mitgeschickten zuerst.</summary>
    property Unsaved: TArray<string> read FUnsaved;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Core.Linter.Files;

/// <summary>Haben AOne und AOther dieselben Zeilen? Zeilenenden und ein Umbruch am Dateiende zählen nicht.</summary>
function SameLines(const AOne, AOther: string): Boolean;
begin
  Result := (AOne = AOther) or
    (string.Join(#10, TTextLines.SplitLikeStrings(AOne)) = string.Join(#10, TTextLines.SplitLikeStrings(AOther)));
end;

{ TChangesBuffers }

constructor TChangesBuffers.Create(const ASent, AOpen: TArray<TChangesCheckText>;
  const AEncodings: IFileEncodings);
var
  mSeen: TDictionary<string, Boolean>;
begin
  inherited Create;
  FEncodings := AEncodings;
  FTexts := TDictionary<string, TChangesCheckText>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    Take(ASent, mSeen);
    Take(AOpen, mSeen);
  finally
    mSeen.Free;
  end;
end;

destructor TChangesBuffers.Destroy;
begin
  FTexts.Free;
  inherited Destroy;
end;

class function TChangesBuffers.KeyOf(const AFileName: string): string;
begin
  Result := TPathKeys.KeyOf(ExpandFileName(AFileName));
end;

procedure TChangesBuffers.Take(const AItems: TArray<TChangesCheckText>; ASeen: TDictionary<string, Boolean>);
var
  mItem: TChangesCheckText;
  mKey, mDisk: string;
begin
  for mItem in AItems do
  begin
    mKey := KeyOf(mItem.FileName);
    if ASeen.ContainsKey(mKey) then
    begin
      Continue;
    end;
    ASeen.Add(mKey, True);
    // Ohne Datei gehört der Text zu keiner Arbeitskopie; gleicht er der Datei, gilt sie.
    if TLinterFiles.ReadText(mItem.FileName, FEncodings, mDisk) and not SameLines(mDisk, mItem.Text) then
    begin
      FTexts.Add(mKey, mItem);
      FUnsaved := FUnsaved + [mItem.FileName];
    end;
  end;
end;

function TChangesBuffers.Read(const AFileName: string; out AText: string): Boolean;
var
  mItem: TChangesCheckText;
begin
  Result := FTexts.TryGetValue(KeyOf(AFileName), mItem);
  if Result then
  begin
    AText := mItem.Text;
  end
  else
  begin
    Result := TLinterFiles.ReadText(AFileName, FEncodings, AText);
  end;
end;

function TChangesBuffers.IsUnsaved(const AFileName: string): Boolean;
begin
  Result := FTexts.ContainsKey(KeyOf(AFileName));
end;

function TChangesBuffers.Reader: TProjectReadText;
begin
  Result := Read;
end;

end.
