/// <summary>Stellt Tasten, Schattentext und Prüfungen des Schattentexts als IAtlasGhostRules bereit.</summary>
/// <remarks>
/// Stellt Tasten, Schattentext und Prüfungen aus Atlas.IDE.Editor.Typing.Internals.GhostKeys, .LearnedSuggestions und
/// .SmartIndent als IAtlasGhostRules für den Editorteil bereit (#1890); die Composition reicht sie beim Anmelden an
/// Atlas.IDE.Editor.Typing.Hosting.Ghost.</remarks>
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
  Atlas.IDE.Editor.Typing.Internals.LearnedSuggestions,
  Atlas.IDE.Editor.Typing.Internals.SmartIndent;

type
  /// <summary>Schattentext als Vertrag; hält den Stand des Records.</summary>
  TGhostTextHandle = class(TInterfacedObject, IAtlasGhostText)
  private
    FText: TAtlasGhostText;
  public
    constructor Create(const ABlock: string; AWritten: Integer);
    function Rest: string;
    function Display: string;
    function NextWord: string;
    procedure Advance(const AText: string);
    function Finished: Boolean;
  end;

{ TGhostTextHandle }

constructor TGhostTextHandle.Create(const ABlock: string; AWritten: Integer);
begin
  inherited Create;
  FText := TAtlasGhostText.Create(ABlock, AWritten);
end;

function TGhostTextHandle.Rest: string;
begin
  Result := FText.Rest;
end;

function TGhostTextHandle.Display: string;
begin
  Result := FText.Display;
end;

function TGhostTextHandle.NextWord: string;
begin
  Result := FText.NextWord;
end;

procedure TGhostTextHandle.Advance(const AText: string);
begin
  FText.Advance(AText);
end;

function TGhostTextHandle.Finished: Boolean;
begin
  Result := FText.Finished;
end;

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
  Result := TGhostTextHandle.Create(ABlock, AWritten);
end;

function TAtlasGhostRules.Written(const ABlock, ACurrent: string): Integer;
begin
  Result := TAtlasLearnedSuggestions.Written(ABlock, ACurrent);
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
