/// <summary>Inhalte des lokalen Verlaufs als gepackte Dateien, benannt nach ihrem Hash.</summary>
/// <remarks>
/// Ordner mit den Inhalten des lokalen Verlaufs (#4005): je Inhalt eine mit TAtlasLocalHistoryPacking gepackte Datei,
/// benannt nach ihrem SHA-256, in einem Unterordner mit dessen ersten zwei Zeichen. Gleiche Inhalte liegen damit einmal
/// da, und jeder lässt sich beim Lesen prüfen.
/// Eine Datei wird nie geändert, nur angelegt, gelöscht oder ersetzt, wenn sie beschädigt ist. Lesen geht darum ohne
/// Sperre; wer ablegt oder aufräumt, hält die Sperrdatei des Verlaufs.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Internals.Contents;

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Ordner mit gepackten Inhalten.</summary>
  TAtlasLocalHistoryContents = class
  private
    /// <summary>Ordner mit Trenner am Ende; es muss ihn noch nicht geben.</summary>
    FFolder: string;
    /// <summary>Datei zu AHash; '', wenn AHash kein SHA-256 ist.</summary>
    function FileOf(const AHash: string): string;
  public
    /// <summary>Inhalte im Ordner AFolder.</summary>
    constructor Create(const AFolder: string);
    /// <summary>Legt ABytes mit dem Hash AHash ab und liefert die gepackte Größe. Was schon unbeschädigt daliegt,
    /// bleibt. Fehler beim Schreiben als Ausnahme.</summary>
    function Put(const AHash: string; const ABytes: TBytes): Int64;
    /// <summary>Liest den Inhalt mit dem Hash AHash; False, wenn er fehlt, nicht lesbar oder beschädigt ist.</summary>
    function TryGet(const AHash: string; out ABytes: TBytes): Boolean;
    /// <summary>Löscht die Inhalte AHashes; gesperrte bleiben liegen.</summary>
    procedure Remove(const AHashes: TArray<string>);
    /// <summary>Löscht alles, was nicht unter AKnown steht: Reste eines Abbruchs und Inhalte ohne Index.</summary>
    procedure RemoveUnknown(AKnown: TDictionary<string, Int64>);
  end;

implementation

uses
  System.IOUtils,
  Atlas.Text.Files,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Packing;

const
  /// <summary>Länge eines SHA-256 als Hexadezimalzahl.</summary>
  cHashLength = 64;
  /// <summary>So viele Zeichen des Hashs nennen den Unterordner.</summary>
  cFolderLength = 2;

{ TAtlasLocalHistoryContents }

constructor TAtlasLocalHistoryContents.Create(const AFolder: string);
begin
  inherited Create;
  FFolder := IncludeTrailingPathDelimiter(AFolder);
end;

function TAtlasLocalHistoryContents.FileOf(const AHash: string): string;
var
  mChar: Char;
begin
  Result := '';
  if Length(AHash) <> cHashLength then
  begin
    Exit;
  end;
  for mChar in AHash do
  begin
    if not CharInSet(mChar, ['0'..'9', 'a'..'f']) then
    begin
      Exit;
    end;
  end;
  Result := FFolder + Copy(AHash, 1, cFolderLength) + PathDelim + AHash;
end;

function TAtlasLocalHistoryContents.Put(const AHash: string; const ABytes: TBytes): Int64;
var
  mFile: string;
  mPacked, mOld: TBytes;
begin
  mFile := FileOf(AHash);
  if TryGet(AHash, mOld) then
  begin
    Exit(TFile.GetSize(mFile));
  end;
  mPacked := TAtlasLocalHistoryPacking.Pack(ABytes);
  TDirectory.CreateDirectory(ExtractFileDir(mFile));
  TAtlasTextFile.Replace(mFile, mPacked);
  Result := Length(mPacked);
end;

function TAtlasLocalHistoryContents.TryGet(const AHash: string; out ABytes: TBytes): Boolean;
var
  mFile: string;
  mPacked: TBytes;
begin
  ABytes := nil;
  mFile := FileOf(AHash);
  Result := (mFile <> '') and TAtlasTextFile.TryReadAllBytes(mFile, mPacked) and
    TAtlasLocalHistoryPacking.TryUnpack(mPacked, AHash, ABytes);
end;

procedure TAtlasLocalHistoryContents.Remove(const AHashes: TArray<string>);
var
  mHash, mFile: string;
begin
  for mHash in AHashes do
  begin
    mFile := FileOf(mHash);
    if mFile <> '' then
    begin
      TTextFiles.DeleteQuietly(mFile);
    end;
  end;
end;

procedure TAtlasLocalHistoryContents.RemoveUnknown(AKnown: TDictionary<string, Int64>);
var
  mFile: string;
begin
  if not TDirectory.Exists(FFolder) then
  begin
    Exit;
  end;
  for mFile in TDirectory.GetFiles(FFolder, '*', TSearchOption.soAllDirectories) do
  begin
    if not AKnown.ContainsKey(ExtractFileName(mFile)) then
    begin
      TTextFiles.DeleteQuietly(mFile);
    end;
  end;
end;

end.
