/// <summary>Andere Units derselben noch nicht übertragenen Änderung, damit der Strukturvergleich „verschoben nach …“
/// erkennt.</summary>
/// <remarks>
/// Andere Units derselben Änderung (#3954): „Verschoben nach …“ gilt nur, wenn Ziel und Quelle zur selben Änderung
/// gehören. Das steht nur fest, wenn der alte Stand der Stand im Repository (Git HEAD, SVN BASE) und der neue die Datei
/// der Arbeitskopie ist: Dann gehören alle übrigen geänderten Units der Arbeitskopie dazu. Bei jedem anderen Paar
/// (Sicherung, ältere Fassung, zwei Revisionen) bleibt die Liste leer, und Verschobenes zählt als entfernt.
/// Startet Prozesse der Versionsverwaltung: nur aus einem Hintergrund-Thread aufrufen.</remarks>
unit Atlas.IDE.VersionControl.StructureView.Units;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.StructureView.Contract;

type
  /// <summary>Andere geänderte Units der Arbeitskopie für den Strukturvergleich.</summary>
  TAtlasStructureUnits = class
  public const
    /// <summary>Höchstens so viele andere Units: Der Vergleich soll auch nach einem großen Umbau schnell sein.
    /// </summary>
    cMaxUnits = 50;
  public
    /// <summary>Die anderen Units der Änderung, zu der AVersions in der Arbeitskopie AVcs gehört; leer beim Vergleich
    /// älterer Stände. ABufferText: Text der Datei im Editor, '' wenn sie nicht offen ist.</summary>
    class function Read(const AVcs: IAtlasVersionControl; const AVersions: TAtlasStructureVersions;
      const ABufferText: string): TArray<TAtlasStructureUnit>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Text.Names,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Files.TextFile;

/// <summary>Text der Datei AFileName im Repository; False, wenn sie dort fehlt.</summary>
function RepositoryText(const AVcs: IAtlasVersionControl; const AFileName: string; out AText: string): Boolean;
var
  mBytes: TBytes;
begin
  AText := '';
  Result := AVcs.FileAt(AFileName, '', mBytes) = TAtlasVcsOutcome.Ok;
  if Result then
  begin
    AText := TAtlasTextFile.Decode(mBytes).Text;
  end;
end;

/// <summary>Sind beide Texte bis auf die Art der Zeilenumbrüche gleich?</summary>
function SameLines(const AFirst, ASecond: string): Boolean;
begin
  Result := string.Join(#10, TTextLines.SplitLines(AFirst)) = string.Join(#10, TTextLines.SplitLines(ASecond));
end;

/// <summary>Ist ANew der heutige Stand der Datei, gespeichert oder im Editor (ABufferText)?</summary>
function IsCurrentText(const ANew: TAtlasStructureSide; const ABufferText: string): Boolean;
var
  mBytes: TBytes;
begin
  Result := TAtlasTextFile.TryReadAllBytes(ANew.FileName, mBytes) and
    (SameLines(ANew.Text, TAtlasTextFile.Decode(mBytes).Text) or
    ((ABufferText <> '') and SameLines(ANew.Text, ABufferText)));
end;

/// <summary>Ist AVersions der Unterschied der Arbeitskopie zum Repository?</summary>
function IsLocalChange(const AVcs: IAtlasVersionControl; const AVersions: TAtlasStructureVersions;
  const ABufferText: string): Boolean;
var
  mText: string;
begin
  Result := IsCurrentText(AVersions.New, ABufferText) and
    RepositoryText(AVcs, AVersions.New.FileName, mText) and SameLines(mText, AVersions.Old.Text);
end;

/// <summary>Liest beide Stände der geänderten Datei AChange; False, wenn sie keine lesbare Unit mehr ist.</summary>
function ReadUnit(const AVcs: IAtlasVersionControl; const AChange: TAtlasVcsChange;
  out AUnit: TAtlasStructureUnit): Boolean;
var
  mBytes: TBytes;
  mOldPath: string;
begin
  AUnit := Default(TAtlasStructureUnit);
  Result := TTextNames.IsPascalFile(AChange.Path) and TAtlasTextFile.TryReadAllBytes(AChange.Path, mBytes);
  if Result then
  begin
    AUnit.FileName := AChange.Path;
    AUnit.NewText := TAtlasTextFile.Decode(mBytes).Text;
    mOldPath := AChange.OldPath;
    if mOldPath = '' then
    begin
      mOldPath := AChange.Path;
    end;
    // Eine neue Unit gibt es im Repository nicht: Der alte Stand bleibt leer.
    RepositoryText(AVcs, mOldPath, AUnit.OldText);
  end;
end;

{ TAtlasStructureUnits }

class function TAtlasStructureUnits.Read(const AVcs: IAtlasVersionControl;
  const AVersions: TAtlasStructureVersions; const ABufferText: string): TArray<TAtlasStructureUnit>;
var
  mChanges: TArray<TAtlasVcsChange>;
  mChange: TAtlasVcsChange;
  mUnits: TList<TAtlasStructureUnit>;
  mUnit: TAtlasStructureUnit;
begin
  Result := nil;
  if not IsLocalChange(AVcs, AVersions, ABufferText) or (AVcs.Changes(mChanges) <> TAtlasVcsOutcome.Ok) then
  begin
    Exit;
  end;
  mUnits := TList<TAtlasStructureUnit>.Create;
  try
    for mChange in mChanges do
    begin
      if (mUnits.Count < cMaxUnits) and not TPathKeys.Same(mChange.Path, AVersions.New.FileName) and
        ReadUnit(AVcs, mChange, mUnit) then
      begin
        mUnits.Add(mUnit);
      end;
    end;
    Result := mUnits.ToArray;
  finally
    mUnits.Free;
  end;
end;

end.
