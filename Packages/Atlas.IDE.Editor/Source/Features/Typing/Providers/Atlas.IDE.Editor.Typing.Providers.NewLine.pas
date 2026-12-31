/// <summary>Stellt die Rechnungen von „Neue Zeile ober- oder unterhalb“ als IAtlasNewLineRules bereit.</summary>
/// <remarks>
/// Stellt die Rechnungen von Atlas.IDE.Editor.Typing.Internals.NewLine als IAtlasNewLineRules für den Editorteil bereit
/// (#700); die Composition reicht sie beim Anmelden an Atlas.IDE.Editor.Typing.Hosting.NewLine.</remarks>
unit Atlas.IDE.Editor.Typing.Providers.NewLine;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Typing.Contract.NewLine;

type
  TAtlasNewLineRules = class(TInterfacedObject, IAtlasNewLineRules)
  public
    /// <inheritdoc/>
    function Insert(const ALines: TArray<string>; ALine: Integer; ADirection: TAtlasNewLineDirection;
      const AOptions: TAtlasNewLineOptions): TAtlasNewLineResult;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasNewLineRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Typing.Internals.NewLine;

{ TAtlasNewLineRules }

class function TAtlasNewLineRules.New: IAtlasNewLineRules;
begin
  Result := TAtlasNewLineRules.Create;
end;

function TAtlasNewLineRules.Insert(const ALines: TArray<string>; ALine: Integer; ADirection: TAtlasNewLineDirection;
  const AOptions: TAtlasNewLineOptions): TAtlasNewLineResult;
begin
  Result := TAtlasNewLine.Insert(ALines, ALine, ADirection, AOptions);
end;

end.
