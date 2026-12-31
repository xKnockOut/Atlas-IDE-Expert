/// <summary>Benannte Layouts der Willkommensseite als JSON lesen und schreiben.</summary>
/// <remarks>
/// Benannte Layouts der Willkommensseite (#767), ohne VCL und Open Tools API.
/// - TAtlasWelcomeLayouts: Liste der Layouts („Standard“, „Arbeit“,
///   „Präsentation“ …) mit dem aktiven; JSON für welcomePage.layouts. Die
///   Vorgabe ist ein Layout „Standard“ mit den Plätzen von Atlas (#753); sie
///   wird als '' gespeichert, damit Export und Zurücksetzen (#723) nur echte
///   Änderungen sehen.</remarks>
unit Atlas.IDE.Welcome.Page.Internals.Layouts;

interface

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract.Layouts;

type
  /// <summary>Lesen und Schreiben von TAtlasWelcomeLayouts (der Record steht im Vertrag).</summary>
  TAtlasWelcomeLayoutsHelper = record helper for TAtlasWelcomeLayouts
    /// <summary>Liste aus welcomePage.layouts und welcomePage.activeLayout; '' oder ungültig = Defaults,
    /// unbekannter Name = erstes Layout.</summary>
    class function FromJson(const AText, AActive: string): TAtlasWelcomeLayouts; static;
    /// <summary>JSON-Liste; '' für die Vorgabe (IsDefault).</summary>
    function ToJson: string;
    /// <summary>Nur ein Layout „Standard“ mit der Anordnung von Atlas (Sichtbarkeit zählt nicht: sie steht in
    /// den Einstellungen der Bereiche).</summary>
    function IsDefault: Boolean;
  end;

implementation

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Internals.Layout;

{ TAtlasWelcomeLayoutsHelper }

function TAtlasWelcomeLayoutsHelper.ToJson: string;
var
  mLayout: TAtlasWelcomeLayout;
begin
  Result := '';
  if IsDefault then
  begin
    Exit;
  end;
  for mLayout in Items do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mLayout.ToJson;
  end;
  Result := '[' + Result + ']';
end;

/// <summary>Layout aus AValue mit getrimmtem Namen; False bei ungültigem Eintrag oder leerem Namen.</summary>
function TryLayoutFrom(AValue: TJSONValue; out ALayout: TAtlasWelcomeLayout): Boolean;
begin
  Result := (AValue is TJSONObject) and TAtlasWelcomeLayout.FromJson(AValue.ToJSON, ALayout);
  if Result then
  begin
    ALayout.Name := Trim(ALayout.Name);
    Result := TAtlasWelcomeLayouts.ValidName(ALayout.Name);
  end;
end;

/// <summary>Gültige Layouts aus AList an ALayouts; ein ungültiger Eintrag fällt weg, doppelte Namen ebenso.
/// </summary>
procedure AddLayouts(var ALayouts: TAtlasWelcomeLayouts; AList: TJSONArray);
var
  mIndex: Integer;
  mLayout: TAtlasWelcomeLayout;
begin
  for mIndex := 0 to AList.Count - 1 do
  begin
    if TryLayoutFrom(AList.Items[mIndex], mLayout) and (ALayouts.IndexOf(mLayout.Name) < 0) then
    begin
      ALayouts.Items := ALayouts.Items + [mLayout];
    end;
  end;
end;

class function TAtlasWelcomeLayoutsHelper.FromJson(const AText, AActive: string): TAtlasWelcomeLayouts;
var
  mValue: TJSONValue;
begin
  Result := TAtlasWelcomeLayouts.Defaults;
  if Trim(AText) <> '' then
  begin
    mValue := TJSONObject.ParseJSONValue(AText);
    try
      if mValue is TJSONArray then
      begin
        Result.Items := nil;
        AddLayouts(Result, TJSONArray(mValue));
      end;
    finally
      mValue.Free;
    end;
  end;
  if Length(Result.Items) = 0 then
  begin
    Result := TAtlasWelcomeLayouts.Defaults;
  end;
  Result.Active := Result.IndexOf(Trim(AActive));
  if Result.Active < 0 then
  begin
    Result.Active := 0;
  end;
end;

function TAtlasWelcomeLayoutsHelper.IsDefault: Boolean;
var
  mLeft, mRight: TAtlasWelcomeLayout;
  mIndex: Integer;
begin
  Result := Length(Items) = 1;
  if not Result then
  begin
    Exit;
  end;
  mLeft := Items[0];
  mRight := TAtlasWelcomeLayout.Atlas;
  // Sichtbarkeit steht in den Einstellungen der Bereiche; für den Vergleich gleich setzen.
  mLeft.Slots := Copy(mLeft.Slots);
  for mIndex := 0 to High(mLeft.Slots) do
  begin
    mLeft.Slots[mIndex].Visible := True;
  end;
  Result := TAtlasWelcomeLayout.Same(mLeft, mRight);
end;

end.
