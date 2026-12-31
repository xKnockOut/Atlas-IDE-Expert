/// <summary>Stellt die Rechnungen von „Einfügen als Delphi-Typen“ als IAtlasPasteAsRules bereit.</summary>
/// <remarks>
/// Stellt die Rechnungen von Atlas.IDE.Editor.Typing.Internals.PasteAs als IAtlasPasteAsRules für den Editorteil bereit
/// (#2558); die Composition reicht sie beim Anmelden an Atlas.IDE.Editor.Typing.Hosting.PasteAs.</remarks>
unit Atlas.IDE.Editor.Typing.Providers.PasteAs;

interface

uses
  System.JSON,
  Atlas.IDE.Editor.Typing.Contract.PasteAs;

type
  TAtlasPasteAsRules = class(TInterfacedObject, IAtlasPasteAsRules)
  public
    /// <inheritdoc/>
    function Handles(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function Arguments(const ARequest: TAtlasPasteAsRequest): string;
    /// <inheritdoc/>
    function ReadAnswer(AValue: TJSONValue): TAtlasPasteAsAnswer;
    /// <inheritdoc/>
    function Inserted(const AText: string; ALine: Integer; const ACode: string): string;
    /// <inheritdoc/>
    function LineCount(const ACode: string): Integer;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasPasteAsRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Typing.Internals.PasteAs;

{ TAtlasPasteAsRules }

class function TAtlasPasteAsRules.New: IAtlasPasteAsRules;
begin
  Result := TAtlasPasteAsRules.Create;
end;

function TAtlasPasteAsRules.Handles(const AFileName: string): Boolean;
begin
  Result := TAtlasPasteAs.Handles(AFileName);
end;

function TAtlasPasteAsRules.Arguments(const ARequest: TAtlasPasteAsRequest): string;
begin
  Result := TAtlasPasteAs.Arguments(ARequest);
end;

function TAtlasPasteAsRules.ReadAnswer(AValue: TJSONValue): TAtlasPasteAsAnswer;
begin
  Result := TAtlasPasteAs.ReadAnswer(AValue);
end;

function TAtlasPasteAsRules.Inserted(const AText: string; ALine: Integer; const ACode: string): string;
begin
  Result := TAtlasPasteAs.Inserted(AText, ALine, ACode);
end;

function TAtlasPasteAsRules.LineCount(const ACode: string): Integer;
begin
  Result := TAtlasPasteAs.LineCount(ACode);
end;

end.
