unit Atlas.IDE.Editor.Typing.Providers.SmartPaste;

// Stellt die Rechnungen von Atlas.IDE.Editor.Typing.SmartPaste als IAtlasSmartPasteRules für den Editorteil bereit
// (#515); die Composition reicht sie beim Anmelden an Atlas.IDE.Editor.Typing.Hosting.SmartPaste.

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Editor.Typing.Contract.SmartPaste;

type
  TAtlasSmartPasteRules = class(TInterfacedObject, IAtlasSmartPasteRules)
  public
    function ModeOf(const AValue: string): TAtlasPasteMode;
    function WantsUses(AMode: TAtlasPasteMode): Boolean;
    function WantsIndent(AMode: TAtlasPasteMode): Boolean;
    function Qualifies(const AText: string): Boolean;
    function Match(const ALines: TArray<string>; ACaret: Integer; const APasted: TArray<string>;
      out AStart: Integer): Boolean;
    function Reindent(const APrefix, AAbove: string; const APasted: TArray<string>; const AIndent: TAtlasPasteIndent;
      out AEdits: TArray<TAtlasIndentEdit>): Boolean;
    function ReadAnalysis(AValue: TJSONValue): TAtlasPasteAnalysis;
    function ReadNames(AValue: TJSONValue): TArray<string>;
    function Selected(const AAnalysis: TAtlasPasteAnalysis): TArray<string>;
    function Named(const AUnits: TArray<string>): string;
    function Arguments(const AUri: string; AStartLine, AStartCharacter, AEndLine, AEndCharacter: Integer): string;
      overload;
    function Arguments(const AUri: string; AStartLine, AStartCharacter, AEndLine, AEndCharacter: Integer;
      const AUnits: TArray<string>): string; overload;
    function Handles(const AFileName: string): Boolean;
    function OffersUses(const AFileName: string): Boolean;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasSmartPasteRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Typing.SmartPaste;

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

function TAtlasSmartPasteRules.ReadNames(AValue: TJSONValue): TArray<string>;
begin
  Result := TAtlasSmartPaste.ReadNames(AValue);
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
