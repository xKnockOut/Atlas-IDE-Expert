/// <summary>Wert des Prüfpunkts completion.items für den Selbsttest: die gezeigten Namen der Liste.</summary>
/// <remarks>
/// Wert des Prüfpunkts completion.items für den Selbsttest (#3638): die Namen der Einträge, die die Liste der
/// Vervollständigung zeigt, in Anzeigereihenfolge. Ohne VCL; die Ansicht des Popups meldet beim Zeigen, Leeren und
/// Schließen über Show, ShowEmpty und Hide; den Meldeweg bekommt sie von der Kompositionswurzel
/// (TAtlasCompletionSources.Publish).</remarks>
unit Atlas.IDE.Editor.Completion.Hosting.ProbeValue;

interface

uses
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Base.Foundation.SelfTest;

type
  TAtlasCompletionProbe = record
  private
    /// <summary>Gibt AValue an APublish weiter; ohne Meldeweg nichts.</summary>
    class procedure Send(const APublish: TAtlasSelfTestPublish; const AValue: TAtlasSelfTestValue); static;
  public
    /// <summary>Die Liste zeigt AItems in der Reihenfolge AOrder (Indizes in AItems; ungültige entfallen): bereite
    /// Liste der Namen.</summary>
    class function Shown(const AItems: TAtlasCompletionItems; const AOrder: TArray<Integer>): TAtlasSelfTestValue;
      static;
    /// <summary>Die Liste ist offen, hat aber keine Treffer (leerer Zustand): bereite, leere Liste.</summary>
    class function NoMatches: TAtlasSelfTestValue; static;
    /// <summary>Keine Liste offen: nicht bereit.</summary>
    class function Closed: TAtlasSelfTestValue; static;
    /// <summary>Die Liste zeigt AItems in der Reihenfolge AOrder: meldet Shown über APublish; ohne Meldeweg
    /// nichts.</summary>
    class procedure Show(const APublish: TAtlasSelfTestPublish; const AItems: TAtlasCompletionItems;
      const AOrder: TArray<Integer>); static;
    /// <summary>Die Liste ist offen, hat aber keine Treffer: meldet NoMatches über APublish.</summary>
    class procedure ShowEmpty(const APublish: TAtlasSelfTestPublish); static;
    /// <summary>Die Liste ist zu: meldet Closed über APublish.</summary>
    class procedure Hide(const APublish: TAtlasSelfTestPublish); static;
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

class procedure TAtlasCompletionProbe.Send(const APublish: TAtlasSelfTestPublish; const AValue: TAtlasSelfTestValue);
begin
  if Assigned(APublish) then
  begin
    APublish(AValue);
  end;
end;

class procedure TAtlasCompletionProbe.Show(const APublish: TAtlasSelfTestPublish; const AItems: TAtlasCompletionItems;
  const AOrder: TArray<Integer>);
begin
  Send(APublish, Shown(AItems, AOrder));
end;

class procedure TAtlasCompletionProbe.ShowEmpty(const APublish: TAtlasSelfTestPublish);
begin
  Send(APublish, NoMatches);
end;

class procedure TAtlasCompletionProbe.Hide(const APublish: TAtlasSelfTestPublish);
begin
  Send(APublish, Closed);
end;

end.
