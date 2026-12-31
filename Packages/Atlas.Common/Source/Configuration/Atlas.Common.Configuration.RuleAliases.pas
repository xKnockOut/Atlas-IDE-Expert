/// <summary>Umbenannte Regelkennungen (#910): frühere Kennung zur heutigen.</summary>
unit Atlas.Common.Configuration.RuleAliases;

interface

type
  /// <summary>Umbenannte Regelkennungen (#910): Konfiguration und Unterdrückungen mit der
  /// früheren Kennung wirken weiter auf die Regel unter ihrer neuen.</summary>
  TRuleIdAliases = class abstract
  public const
    /// <summary>Frühere Kennungen; die heutige steht an derselben Stelle in cCurrentIds.</summary>
    cFormerIds: array[0..1] of string = ('recursive-property-accessor', 'owned-field-not-freed');
    /// <summary>Heutige Kennungen zu cFormerIds.</summary>
    cCurrentIds: array[0..1] of string = ('setter-recursion', 'field-not-freed');
  public
    /// <summary>Heutige Kennung zu AId; AId selbst, wenn sie nicht umbenannt wurde.</summary>
    class function Current(const AId: string): string; static;
  end;

implementation

uses
  System.SysUtils;

{ TRuleIdAliases }

class function TRuleIdAliases.Current(const AId: string): string;
var
  mIndex: Integer;
begin
  for mIndex := Low(cFormerIds) to High(cFormerIds) do
  begin
    if SameText(AId, cFormerIds[mIndex]) then
    begin
      Exit(cCurrentIds[mIndex]);
    end;
  end;
  Result := AId;
end;

end.
