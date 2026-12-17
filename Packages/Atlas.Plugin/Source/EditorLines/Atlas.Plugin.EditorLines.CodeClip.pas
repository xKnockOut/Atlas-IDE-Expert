/// <summary>Codefläche einer Editorzeile ohne VCL und Open Tools API: wo ein Zeichner bei waagrechtem Bildlauf zeichnen
/// darf.</summary>
/// <remarks>
/// Codefläche einer Editorzeile, ohne VCL und Open Tools API: Bei waagrechtem
/// Bildlauf ruft die IDE die Zeichner einer Zeile mit Rechtecken ab dem linken
/// Rand auf und beschneidet den DC nicht. Was ein Zeichner links vom Code
/// setzt (Textlauf, Wellenlinie, Fehlertext, Inlay-Hint, Marke hinter dem
/// Zeilenende), landet sonst über Zeilennummern und Rinnenspalten. Visible
/// liefert die Fläche, in der eine Zeile sichtbar ist; den DC beschneidet
/// TAtlasEditorCodeClip (Atlas.ToolsApi.Editor.Refresh).
/// </remarks>
unit Atlas.Plugin.EditorLines.CodeClip;

interface

uses
  System.Types;

type
  TAtlasCodeClip = record
  public
    /// <summary>Fläche, in der ARect sichtbar ist: ab dem linken Rand der Codefläche ACode (ohne Code,
    /// ACode.Right &lt;= ACode.Left, ganz ARect); leer, wenn ARect ganz links davon liegt.</summary>
    class function Visible(const ARect, ACode: TRect): TRect; static;
  end;

implementation

uses
  System.Math;

{ TAtlasCodeClip }

class function TAtlasCodeClip.Visible(const ARect, ACode: TRect): TRect;
begin
  Result := ARect;
  if (ACode.Right > ACode.Left) and (Result.Left < ACode.Left) then
  begin
    Result.Left := Min(ACode.Left, Result.Right);
  end;
end;

end.
