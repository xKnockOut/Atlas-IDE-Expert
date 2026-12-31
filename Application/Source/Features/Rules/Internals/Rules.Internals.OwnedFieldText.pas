/// <summary>Text zum Grund, warum die Freigabe eines Felds unklar ist.</summary>
/// <remarks>
/// TOwnedFields (Semantics) liefert den Grund als Aufzählung; den Satz dazu brauchen die Regel
/// owned-field-free-unclear und die Besitz-Übersicht.</remarks>
unit Rules.Internals.OwnedFieldText;

interface

uses
  Atlas.Common.Semantics.OwnedFields;

type
  TOwnedFieldText = class
  public
    /// <summary>Grund von AField in der eingestellten Sprache, z. B. "wird von TFoo.Take zurückgegeben"; '' ohne
    /// Grund.</summary>
    class function Reason(const AField: TOwnedField): string; static;
  end;

implementation

uses
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Gründe in beiden Sprachen (#1458).</summary>
  TReasonText = (IsReturnedBy, IsPassedTo1In, IsAlsoAssignedWithoutCreate, CanBeSetFromOutside);

const
  cTexts: array[TReasonText] of TAtlasText = (
    (De: 'wird von %s zurückgegeben'; En: 'is returned by %s'),
    (De: 'wird in %s an %s übergeben'; En: 'is passed to %1:s in %0:s'),
    (De: 'wird in %s auch ohne Create zugewiesen'; En: 'is also assigned without Create in %s'),
    (De: 'kann über die Property %s von außen gesetzt werden'; En: 'can be set from outside via the property %s'));

{$SCOPEDENUMS OFF}

{ TOwnedFieldText }

class function TOwnedFieldText.Reason(const AField: TOwnedField): string;
begin
  case AField.Reason of
    TOwnedFieldReason.Returned:
      Result := cTexts[TReasonText.IsReturnedBy].Fmt([AField.ReasonMethod]);
    TOwnedFieldReason.HandedOver:
      Result := cTexts[TReasonText.IsPassedTo1In].Fmt([AField.ReasonMethod, AField.ReasonTarget]);
    TOwnedFieldReason.AssignedWithoutCreate:
      Result := cTexts[TReasonText.IsAlsoAssignedWithoutCreate].Fmt([AField.ReasonMethod]);
    TOwnedFieldReason.WritableProperty:
      Result := cTexts[TReasonText.CanBeSetFromOutside].Fmt([AField.ReasonTarget]);
  else
    Result := '';
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.OwnedFieldText', cTexts);

end.
