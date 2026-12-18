/// <summary>Wert des Prüfpunkts completion.items für den Selbsttest: die gezeigten Namen der Liste.</summary>
/// <remarks>
/// Wert des Prüfpunkts completion.items für den Selbsttest (#3638): die Namen der Einträge, die die Liste der
/// Vervollständigung zeigt, in Anzeigereihenfolge. Ohne VCL; die Ansicht des Popups meldet beim Zeigen, Leeren und
/// Schließen über Show, ShowEmpty und Hide, die Kompositionswurzel des Moduls setzt den Meldeweg (Publish).</remarks>
unit Atlas.IDE.Editor.Completion.Hosting.ProbeValue;

interface

uses
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Base.Foundation.SelfTest;

type
  TAtlasCompletionProbe = class
  private class var
    FPublish: TAtlasSelfTestPublish;
    /// <summary>Gibt AValue an den Meldeweg weiter, wenn die Kompositionswurzel ihn gesetzt hat.</summary>
    class procedure Send(const AValue: TAtlasSelfTestValue); static;
  public
    /// <summary>Die Liste zeigt AItems in der Reihenfolge AOrder (Indizes in AItems; ungültige entfallen): bereite
    /// Liste der Namen.</summary>
    class function Shown(const AItems: TAtlasCompletionItems; const AOrder: TArray<Integer>): TAtlasSelfTestValue;
      static;
    /// <summary>Die Liste ist offen, hat aber keine Treffer (leerer Zustand): bereite, leere Liste.</summary>
    class function NoMatches: TAtlasSelfTestValue; static;
    /// <summary>Keine Liste offen: nicht bereit.</summary>
    class function Closed: TAtlasSelfTestValue; static;
    /// <summary>Die Liste zeigt AItems in der Reihenfolge AOrder: meldet Shown über Publish; ohne Meldeweg nichts.
    /// </summary>
    class procedure Show(const AItems: TAtlasCompletionItems; const AOrder: TArray<Integer>); static;
    /// <summary>Die Liste ist offen, hat aber keine Treffer: meldet NoMatches.</summary>
    class procedure ShowEmpty; static;
    /// <summary>Die Liste ist zu: meldet Closed.</summary>
    class procedure Hide; static;
    /// <summary>Meldeweg an den Selbsttest; setzt die Kompositionswurzel, nil nimmt ihn zurück.</summary>
    class property Publish: TAtlasSelfTestPublish read FPublish write FPublish;
  end;

implementation

{ TAtlasCompletionProbe }

class function TAtlasCompletionProbe.Shown(const AItems: TAtlasCompletionItems; const AOrder: TArray<Integer>):
  TAtlasSelfTestValue;
var
  mPosition: Integer;
  mCount: Integer;
begin
  Result := NoMatches;
  SetLength(Result.Items, Length(AOrder));
  mCount := 0;
  for mPosition := 0 to High(AOrder) do
  begin
    if (AOrder[mPosition] >= 0) and (AOrder[mPosition] < Length(AItems)) then
    begin
      Result.Items[mCount] := AItems[AOrder[mPosition]].Name;
      Inc(mCount);
    end;
  end;
  SetLength(Result.Items, mCount);
end;

class function TAtlasCompletionProbe.NoMatches: TAtlasSelfTestValue;
begin
  Result := Default(TAtlasSelfTestValue);
  Result.Ready := True;
  Result.IsList := True;
end;

class function TAtlasCompletionProbe.Closed: TAtlasSelfTestValue;
begin
  Result := Default(TAtlasSelfTestValue);
end;

class procedure TAtlasCompletionProbe.Send(const AValue: TAtlasSelfTestValue);
begin
  if Assigned(FPublish) then
  begin
    FPublish(AValue);
  end;
end;

class procedure TAtlasCompletionProbe.Show(const AItems: TAtlasCompletionItems; const AOrder: TArray<Integer>);
begin
  Send(Shown(AItems, AOrder));
end;

class procedure TAtlasCompletionProbe.ShowEmpty;
begin
  Send(NoMatches);
end;

class procedure TAtlasCompletionProbe.Hide;
begin
  Send(Closed);
end;

end.
