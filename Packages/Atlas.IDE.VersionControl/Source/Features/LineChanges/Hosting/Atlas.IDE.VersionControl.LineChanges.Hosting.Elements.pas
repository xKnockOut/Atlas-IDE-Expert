/// <summary>Marke in der Rinne und Randanzeige der Zeilenhistorie als gezeichnete Elemente von Base.</summary>
/// <remarks>
/// Beide lassen sich je Datei in .atlas ausblenden (#628): Vor dem Zeichnen fragt das Hosting GutterHidden bzw.
/// BlameHidden, danach meldet es mit Painted, was wo steht (Rechtsklick „Ausblenden“).</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Elements;

interface

uses
  System.Types,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.Hide,
  Atlas.IDE.Base.Foundation.EditorElements;

type
  /// <summary>Elemente der Änderungsmarken bei IAtlasEditorElements; AElements nil = Dienst fehlt.</summary>
  TAtlasLineElements = class
  private
    /// <summary>Ist AElement in der ganzen Datei AFileName ausgeblendet?</summary>
    class function Hidden(const AElements: IAtlasEditorElements; AElement: TAtlasDrawnElement;
      const AFileName: string): Boolean; static;
  public
    /// <summary>Marken in der Rinne für AFileName ausgeblendet?</summary>
    class function GutterHidden(const AElements: IAtlasEditorElements; const AFileName: string): Boolean; static;
    /// <summary>Zeilenhistorie für AFileName ausgeblendet?</summary>
    class function BlameHidden(const AElements: IAtlasEditorElements; const AFileName: string): Boolean; static;
    /// <summary>Marke in der Rinne an Zeile ALine mit dem Text ALineText.</summary>
    class function Gutter(const AFileName: string; ALine: Integer;
      const ALineText: string): TAtlasHideTarget; static;
    /// <summary>Zeilenhistorie an Zeile ALine mit dem Text ALineText.</summary>
    class function Blame(const AFileName: string; ALine: Integer; const ALineText: string): TAtlasHideTarget; static;
    /// <summary>Meldet, dass ATarget auf ARect gezeichnet ist.</summary>
    class procedure Painted(const AElements: IAtlasEditorElements; const ATarget: TAtlasHideTarget;
      const ARect: TRect; ATopRow, ALineHeight: Integer); static;
  end;

implementation

{ TAtlasLineElements }

class function TAtlasLineElements.Hidden(const AElements: IAtlasEditorElements; AElement: TAtlasDrawnElement;
  const AFileName: string): Boolean;
begin
  Result := (AElements <> nil) and AElements.FileHidden(AElement, AFileName);
end;

class function TAtlasLineElements.GutterHidden(const AElements: IAtlasEditorElements;
  const AFileName: string): Boolean;
begin
  Result := Hidden(AElements, TAtlasDrawnElement.GitGutter, AFileName);
end;

class function TAtlasLineElements.BlameHidden(const AElements: IAtlasEditorElements;
  const AFileName: string): Boolean;
begin
  Result := Hidden(AElements, TAtlasDrawnElement.GitBlame, AFileName);
end;

class function TAtlasLineElements.Gutter(const AFileName: string; ALine: Integer;
  const ALineText: string): TAtlasHideTarget;
begin
  Result := TAtlasHideTarget.Create(TAtlasDrawnElement.GitGutter, AFileName, ALine, ALineText);
end;

class function TAtlasLineElements.Blame(const AFileName: string; ALine: Integer;
  const ALineText: string): TAtlasHideTarget;
begin
  Result := TAtlasHideTarget.Create(TAtlasDrawnElement.GitBlame, AFileName, ALine, ALineText);
end;

class procedure TAtlasLineElements.Painted(const AElements: IAtlasEditorElements; const ATarget: TAtlasHideTarget;
  const ARect: TRect; ATopRow, ALineHeight: Integer);
begin
  if AElements <> nil then
  begin
    AElements.Painted(ATarget, ARect, ATopRow, ALineHeight);
  end;
end;

end.
