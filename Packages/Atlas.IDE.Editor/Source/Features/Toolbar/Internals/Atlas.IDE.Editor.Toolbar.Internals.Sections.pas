/// <summary>Abschnitte der Datei im Editor für die Editorleiste (#1101).</summary>
/// <remarks>
/// Liest den Text über TAtlasSectionScanner nur, wenn sich Fassung oder Datei geändert haben: Die Leiste fragt in jedem
/// Takt.</remarks>
unit Atlas.IDE.Editor.Toolbar.Internals.Sections;

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Editor.Sections,
  Atlas.IDE.Editor.Toolbar.Contract;

type
  /// <summary>Abschnitte der zuletzt gelesenen Datei.</summary>
  TAtlasToolbarSections = class(TInterfacedObject, IAtlasToolbarSections)
  private
    FFileName: string;
    FVersion: Cardinal;
    FSections: TAtlasUnitSections;
  public
    /// <inheritdoc/>
    procedure Read(const AFileName, AText: string; AVersion: Cardinal);
    /// <inheritdoc/>
    procedure Forget;
    /// <inheritdoc/>
    function FileName: string;
    /// <inheritdoc/>
    function SectionAt(ALine, ACharacter: Integer): TAtlasCodeSection;
    /// <inheritdoc/>
    function Target(ATarget: TAtlasSectionTarget; ALine, ACharacter: Integer;
      out ATargetLine, ATargetCharacter: Integer): Boolean;
    /// <inheritdoc/>
    function UsesToward(ALine, ACharacter: Integer; out AToImplementation: Boolean): Boolean;
  end;

implementation

uses
  Atlas.Text.PathKeys;

{ TAtlasToolbarSections }

procedure TAtlasToolbarSections.Read(const AFileName, AText: string; AVersion: Cardinal);
begin
  if (AVersion <> FVersion) or not TPathKeys.Same(AFileName, FFileName) then
  begin
    FSections := TAtlasSectionScanner.Scan(AText);
    FVersion := AVersion;
    FFileName := AFileName;
  end;
end;

procedure TAtlasToolbarSections.Forget;
begin
  FFileName := '';
end;

function TAtlasToolbarSections.FileName: string;
begin
  Result := FFileName;
end;

function TAtlasToolbarSections.SectionAt(ALine, ACharacter: Integer): TAtlasCodeSection;
begin
  Result := FSections.SectionAt(ALine, ACharacter);
end;

function TAtlasToolbarSections.Target(ATarget: TAtlasSectionTarget; ALine, ACharacter: Integer;
  out ATargetLine, ATargetCharacter: Integer): Boolean;
var
  mMark: TAtlasSectionMark;
begin
  Result := FSections.Target(ATarget, ALine, ACharacter, mMark);
  ATargetLine := mMark.Line;
  ATargetCharacter := mMark.Character;
end;

function TAtlasToolbarSections.UsesToward(ALine, ACharacter: Integer; out AToImplementation: Boolean): Boolean;
begin
  Result := FSections.UsesToggle(ALine, ACharacter, AToImplementation);
end;

end.
