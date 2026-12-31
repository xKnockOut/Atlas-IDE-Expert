/// <summary>Stellt Tasten, Schattentext und Prüfungen des Schattentexts (#1890) als IAtlasGhostRules bereit.</summary>
/// <remarks>Gerechnet wird in Atlas.IDE.Editor.Typing.Internals.GhostKeys, .GhostText, .LearnedSuggestions und
/// .SmartIndent.</remarks>
unit Atlas.IDE.Editor.Typing.Providers.Ghost;

interface

uses
  System.Classes,
  Atlas.IDE.Editor.Typing.Contract.Ghost;

type
  TAtlasGhostRules = class(TInterfacedObject, IAtlasGhostRules)
  public
    /// <inheritdoc/>
    function KeyOf(AKey: Word; AShift: TShiftState): TAtlasGhostKey;
    /// <inheritdoc/>
    function NewText(const ABlock: string; AWritten: Integer): IAtlasGhostText;
    /// <inheritdoc/>
    function Written(const ABlock, ACurrent: string): Integer;
    /// <inheritdoc/>
    function EvidenceText(const AFileName: string; ALine: Integer): string;
    /// <inheritdoc/>
    function Applies(const APreviousText: string): Boolean;
    /// <inheritdoc/>
    function IsSource(const AFileName: string): Boolean;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasGhostRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Typing.Contract.Learned,
  Atlas.IDE.Editor.Typing.Internals.GhostKeys,
  Atlas.IDE.Editor.Typing.Internals.GhostText,
  Atlas.IDE.Editor.Typing.Internals.LearnedSuggestions,
  Atlas.IDE.Editor.Typing.Internals.SmartIndent;

{ TAtlasGhostRules }

class function TAtlasGhostRules.New: IAtlasGhostRules;
begin
  Result := TAtlasGhostRules.Create;
end;

function TAtlasGhostRules.KeyOf(AKey: Word; AShift: TShiftState): TAtlasGhostKey;
begin
  Result := TAtlasGhostKeys.KeyOf(AKey, AShift);
end;

function TAtlasGhostRules.NewText(const ABlock: string; AWritten: Integer): IAtlasGhostText;
begin
  Result := TAtlasGhostText.Create(ABlock, AWritten);
end;

function TAtlasGhostRules.Written(const ABlock, ACurrent: string): Integer;
begin
  Result := TAtlasGhostText.Written(ABlock, ACurrent);
end;

function TAtlasGhostRules.EvidenceText(const AFileName: string; ALine: Integer): string;
var
  mEvidence: TAtlasLearnedEvidence;
begin
  mEvidence.FileName := AFileName;
  mEvidence.Line := ALine;
  Result := TAtlasLearnedSuggestions.EvidenceText(mEvidence);
end;

function TAtlasGhostRules.Applies(const APreviousText: string): Boolean;
begin
  Result := TAtlasSmartIndent.Applies(APreviousText);
end;

function TAtlasGhostRules.IsSource(const AFileName: string): Boolean;
begin
  Result := TAtlasSmartIndent.IsSource(AFileName);
end;

end.
