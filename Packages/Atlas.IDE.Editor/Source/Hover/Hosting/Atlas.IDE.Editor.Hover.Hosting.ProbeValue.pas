/// <summary>Wert des Prüfpunkts hover.text für den Selbsttest: der Text, den der Hover-Tooltip zeigt.</summary>
/// <remarks>
/// Wert des Prüfpunkts hover.text für den Selbsttest (#3638): der Text, den der Hover-Tooltip zeigt. Zeilen getrennt
/// durch #10: Deklaration, Doku als Klartext, Wert im angehaltenen Debugger, dann die Befunde an der Stelle als
/// „Regel: Meldung“ (Fehler zuerst wie im Tooltip). Ohne VCL; der Tooltip meldet beim Zeigen, Auffrischen und
/// Schließen über Show und Hide, die Kompositionswurzel des Moduls setzt den Meldeweg (Publish).</remarks>
unit Atlas.IDE.Editor.Hover.Hosting.ProbeValue;

interface

uses
  Atlas.IDE.Editor.Hover.Hosting.View,
  Atlas.IDE.Base.Foundation.SelfTest;

type
  TAtlasHoverProbe = class
  private class var
    FPublish: TAtlasSelfTestPublish;
  public
    /// <summary>Der Tooltip zeigt AView: bereiter Text; ohne jeden Inhalt ein bereiter, leerer Text.</summary>
    class function Shown(const AView: TAtlasHoverView): TAtlasSelfTestValue; static;
    /// <summary>Kein Tooltip offen: nicht bereit.</summary>
    class function Closed: TAtlasSelfTestValue; static;
    /// <summary>Der Tooltip zeigt AView: meldet Shown über Publish; ohne Meldeweg nichts.</summary>
    class procedure Show(const AView: TAtlasHoverView); static;
    /// <summary>Der Tooltip ist zu: meldet Closed.</summary>
    class procedure Hide; static;
    /// <summary>Meldeweg an den Selbsttest; setzt die Kompositionswurzel, nil nimmt ihn zurück.</summary>
    class property Publish: TAtlasSelfTestPublish read FPublish write FPublish;
  end;

implementation

uses
  System.SysUtils;

procedure AddLine(var AText: string; const ALine: string);
begin
  if ALine = '' then
  begin
    Exit;
  end;
  if AText <> '' then
  begin
    AText := AText + #10;
  end;
  AText := AText + ALine;
end;

{ TAtlasHoverProbe }

class function TAtlasHoverProbe.Shown(const AView: TAtlasHoverView): TAtlasSelfTestValue;
var
  mText: string;
  mIndex: Integer;
begin
  Result := Default(TAtlasSelfTestValue);
  Result.Ready := True;
  mText := '';
  AddLine(mText, AView.Data.Declaration);
  AddLine(mText, AView.Data.Documentation);
  AddLine(mText, AView.Data.Value);
  for mIndex in AView.ProblemOrder do
  begin
    AddLine(mText, AView.Problems[mIndex].Code + ': ' + AView.Problems[mIndex].Message);
  end;
  Result.Text := mText;
end;

class function TAtlasHoverProbe.Closed: TAtlasSelfTestValue;
begin
  Result := Default(TAtlasSelfTestValue);
end;

class procedure TAtlasHoverProbe.Show(const AView: TAtlasHoverView);
begin
  if Assigned(FPublish) then
  begin
    FPublish(Shown(AView));
  end;
end;

class procedure TAtlasHoverProbe.Hide;
begin
  if Assigned(FPublish) then
  begin
    FPublish(Closed);
  end;
end;

end.
