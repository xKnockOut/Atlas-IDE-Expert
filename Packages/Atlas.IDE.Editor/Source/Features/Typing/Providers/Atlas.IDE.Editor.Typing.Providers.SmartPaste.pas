/// <summary>Stellt die Rechnungen von „Einfügen mit uses-Ergänzung“ als IAtlasSmartPasteRules bereit.</summary>
/// <remarks>
/// Stellt die Rechnungen von Atlas.IDE.Editor.Typing.Internals.SmartPaste als IAtlasSmartPasteRules für den Editorteil
/// bereit (#515); die Composition reicht sie beim Anmelden an Atlas.IDE.Editor.Typing.Hosting.SmartPaste.</remarks>
unit Atlas.IDE.Editor.Typing.Providers.SmartPaste;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Editor.Typing.Contract.SmartPaste;

type
  TAtlasSmartPasteRules = class(TInterfacedObject, IAtlasSmartPasteRules)
  public
    /// <inheritdoc/>
    function ModeOf(const AValue: string): TAtlasPasteMode;
    /// <inheritdoc/>
    function WantsUses(AMode: TAtlasPasteMode): Boolean;
    /// <inheritdoc/>
    function WantsIndent(AMode: TAtlasPasteMode): Boolean;
    /// <inheritdoc/>
    function Qualifies(const AText: string): Boolean;
    /// <inheritdoc/>
    function Match(const ALines: TArray<string>; ACaret: Integer; const APasted: TArray<string>;
      out AStart: Integer): Boolean;
    /// <inheritdoc/>
    function Reindent(const APrefix, AAbove: string; const APasted: TArray<string>; const AIndent: TAtlasPasteIndent;
      out AEdits: TArray<TAtlasIndentEdit>): Boolean;
    /// <inheritdoc/>
    procedure MoveEnds(const AEdits: TArray<TAtlasIndentEdit>; ALastLine: Integer; var AStartCharacter,
      AEndCharacter: Integer);
    /// <inheritdoc/>
    function ReadAnalysis(AValue: TJSONValue): TAtlasPasteAnalysis;
    /// <inheritdoc/>
    function ReadUses(AValue: TJSONValue): TAtlasPasteUses;
    /// <inheritdoc/>
    function Selected(const AAnalysis: TAtlasPasteAnalysis): TArray<string>;
    /// <inheritdoc/>
    function Named(const AUnits: TArray<string>): string;
    /// <inheritdoc/>
    function Arguments(const AUri: string; AStartLine, AStartCharacter, AEndLine, AEndCharacter: Integer): string;
      overload;
    /// <inheritdoc/>
    function Arguments(const AUri: string; AStartLine, AStartCharacter, AEndLine, AEndCharacter: Integer;
      const AUnits: TArray<string>): string; overload;
    /// <inheritdoc/>
    function Handles(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function OffersUses(const AFileName: string): Boolean;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasSmartPasteRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Typing.Internals.SmartPaste;

{ TAtlasSmartPasteRules }

class function TAtlasSmartPasteRules.New: IAtlasSmartPasteRules;
begin
  Result := TAtlasSmartPasteRules.Create;
end;

function TAtlasSmartPasteRules.ModeOf(const AValue: string): TAtlasPasteMode;
begin
  Result := TAtlasSmartPaste.ModeOf(AValue);
end;

function TAtlasSmartPasteRules.WantsUses(AMode: TAtlasPasteMode): Boolean;
begin
  Result := TAtlasSmartPaste.WantsUses(AMode);
end;

function TAtlasSmartPasteRules.WantsIndent(AMode: TAtlasPasteMode): Boolean;
begin
  Result := TAtlasSmartPaste.WantsIndent(AMode);
end;

function TAtlasSmartPasteRules.Qualifies(const AText: string): Boolean;
begin
  Result := TAtlasSmartPaste.Qualifies(AText);
end;

function TAtlasSmartPasteRules.Match(const ALines: TArray<string>; ACaret: Integer; const APasted: TArray<string>;
  out AStart: Integer): Boolean;
begin
  Result := TAtlasSmartPaste.Match(ALines, ACaret, APasted, AStart);
end;

function TAtlasSmartPasteRules.Reindent(const APrefix, AAbove: string; const APasted: TArray<string>;
  const AIndent: TAtlasPasteIndent; out AEdits: TArray<TAtlasIndentEdit>): Boolean;
begin
  Result := TAtlasSmartPaste.Reindent(APrefix, AAbove, APasted, AIndent, AEdits);
end;

function TAtlasSmartPasteRules.ReadAnalysis(AValue: TJSONValue): TAtlasPasteAnalysis;
begin
  Result := TAtlasSmartPaste.ReadAnalysis(AValue);
end;

procedure TAtlasSmartPasteRules.MoveEnds(const AEdits: TArray<TAtlasIndentEdit>; ALastLine: Integer;
  var AStartCharacter, AEndCharacter: Integer);
begin
  TAtlasSmartPaste.MoveEnds(AEdits, ALastLine, AStartCharacter, AEndCharacter);
end;

function TAtlasSmartPasteRules.ReadUses(AValue: TJSONValue): TAtlasPasteUses;
begin
  Result := TAtlasSmartPaste.ReadUses(AValue);
end;

function TAtlasSmartPasteRules.Selected(const AAnalysis: TAtlasPasteAnalysis): TArray<string>;
begin
  Result := TAtlasSmartPaste.Selected(AAnalysis);
end;

function TAtlasSmartPasteRules.Named(const AUnits: TArray<string>): string;
begin
  Result := TAtlasSmartPaste.Named(AUnits);
end;

function TAtlasSmartPasteRules.Arguments(const AUri: string; AStartLine, AStartCharacter, AEndLine,
  AEndCharacter: Integer): string;
begin
  Result := TAtlasSmartPaste.Arguments(AUri, AStartLine, AStartCharacter, AEndLine, AEndCharacter);
end;

function TAtlasSmartPasteRules.Arguments(const AUri: string; AStartLine, AStartCharacter, AEndLine,
  AEndCharacter: Integer; const AUnits: TArray<string>): string;
begin
  Result := TAtlasSmartPaste.Arguments(AUri, AStartLine, AStartCharacter, AEndLine, AEndCharacter, AUnits);
end;

function TAtlasSmartPasteRules.Handles(const AFileName: string): Boolean;
begin
  Result := TAtlasSmartPaste.Handles(AFileName);
end;

function TAtlasSmartPasteRules.OffersUses(const AFileName: string): Boolean;
begin
  Result := TAtlasSmartPaste.OffersUses(AFileName);
end;

end.
