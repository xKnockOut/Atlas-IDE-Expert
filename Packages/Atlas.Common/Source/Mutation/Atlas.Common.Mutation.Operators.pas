/// <summary>Kennungen der Mutationsoperatoren (#1460) und Anwenden eines Mutanten auf den Quelltext.</summary>
unit Atlas.Common.Mutation.Operators;

interface

uses
  Atlas.Common.Mutation.Contract;

type
  /// <summary>Kennungen der Mutationsoperatoren (#1460) und Anwenden eines Mutanten auf den Quelltext.</summary>
  TMutation = class abstract
  public const
    /// <summary>Kennung in Kommentaren, die eine Zeile oder Routine ausnimmt:
    /// "// atlas-ignore: mutation" (auch "// lsp-ignore: mutation").</summary>
    cIgnoreId = 'mutation';
  public
    /// <summary>Menge aller Mutationsoperatoren.</summary>
    class function AllOperators: TMutationOperators; static;
    /// <summary>Kennung für Einstellungen und JSON, z. B. "boundary".</summary>
    class function OperatorId(AOperator: TMutationOperator): string; static;
    /// <summary>Operator zur Kennung (Groß-/Kleinschreibung egal); False, wenn es keinen gibt.</summary>
    class function TryParseOperator(const AId: string; out AOperator: TMutationOperator): Boolean; static;
    /// <summary>Operatoren aus einer Liste von Kennungen; unbekannte landen in AUnknown.</summary>
    class function ParseOperators(const AIds: TArray<string>; out AUnknown: TArray<string>): TMutationOperators;
      static;
    /// <summary>AText mit dem Mutanten AMutant; die Offsets müssen zu AText passen.</summary>
    class function Apply(const AText: string; const AMutant: TMutant): string; static;
  end;

implementation

uses
  System.SysUtils;

const
  cOperatorIds: array[TMutationOperator] of string = ('boundary', 'equality', 'logical', 'not', 'arithmetic',
    'increment', 'boolean', 'number', 'statement', 'exit');

{ TMutation }

class function TMutation.AllOperators: TMutationOperators;
begin
  Result := [Low(TMutationOperator)..High(TMutationOperator)];
end;

class function TMutation.OperatorId(AOperator: TMutationOperator): string;
begin
  Result := cOperatorIds[AOperator];
end;

class function TMutation.TryParseOperator(const AId: string; out AOperator: TMutationOperator): Boolean;
var
  mOperator: TMutationOperator;
begin
  for mOperator := Low(TMutationOperator) to High(TMutationOperator) do
  begin
    if SameText(cOperatorIds[mOperator], Trim(AId)) then
    begin
      AOperator := mOperator;
      Exit(True);
    end;
  end;
  AOperator := Low(TMutationOperator);
  Result := False;
end;

class function TMutation.ParseOperators(const AIds: TArray<string>; out AUnknown: TArray<string>):
  TMutationOperators;
var
  mId: string;
  mOperator: TMutationOperator;
begin
  Result := [];
  AUnknown := nil;
  for mId in AIds do
  begin
    if TryParseOperator(mId, mOperator) then
    begin
      Include(Result, mOperator);
    end
    else if Trim(mId) <> '' then
    begin
      AUnknown := AUnknown + [mId];
    end;
  end;
end;

class function TMutation.Apply(const AText: string; const AMutant: TMutant): string;
begin
  Result := Copy(AText, 1, AMutant.StartOffset) + AMutant.Replacement + Copy(AText, AMutant.EndOffset + 1, MaxInt);
end;

end.
