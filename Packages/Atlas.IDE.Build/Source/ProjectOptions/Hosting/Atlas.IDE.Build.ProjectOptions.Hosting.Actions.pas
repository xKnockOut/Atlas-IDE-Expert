/// <summary>Aktionen einer Zelle der Projektoptionen ohne Open Tools API und VCL: welche angeboten werden und ihre
/// Schreibschritte.</summary>
/// <remarks>
/// Projektoptionen bearbeiten (#3875), Kern ohne Open Tools API und ohne VCL: Aktionen einer Zelle (Bearbeiten,
/// auf Basis übernehmen, in alle Spalten übernehmen, auf geerbten Wert zurücksetzen, Wert aus dem anderen Projekt
/// übernehmen) und ihre Schreibschritte über die Sitzung. Welche Aktion angeboten wird, folgt aus der Tabelle und,
/// wenn eine Sitzung da ist, aus den Ebenen in der IDE.</remarks>
unit Atlas.IDE.Build.ProjectOptions.Hosting.Actions;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.IDE.Build.ProjectOptions.Hosting.Edit;

type
  {$SCOPEDENUMS ON}
  TAtlasProjectOptionAction = (Edit, MoveToBase, CopyToAll, ResetToInherited, TakeFromOther);
  {$SCOPEDENUMS OFF}

  TAtlasProjectOptionActions = class
  strict private
    /// <summary>Zelle in Zeile ARow und Spalte AColumn in ACell; False, wenn es sie nicht gibt oder sie leer
    /// ist.</summary>
    class function CellAt(const AView: TAtlasProjectOptionsView; ARow, AColumn: Integer;
      out ACell: TAtlasProjectOptionCell): Boolean; static;
    /// <summary>Gibt es Zeile ARow und Spalte AColumn in der Tabelle?</summary>
    class function Valid(const AView: TAtlasProjectOptionsView; ARow, AColumn: Integer): Boolean; static;
  public
    /// <summary>Spalte des anderen Projekts mit gleicher Konfiguration, Plattform und Basis; -1 ohne.</summary>
    class function Counterpart(const AView: TAtlasProjectOptionsView; AColumn: Integer): Integer; static;
    /// <summary>Angebotene Aktionen der Zelle. Ohne Sitzung (ASession nil) wird „Zurücksetzen“ nie angeboten,
    /// weil nur die IDE weiß, ob der Wert auf der Ebene eigen gesetzt ist; mit Sitzung bietet eine Spalte ohne
    /// Ebene im Projekt nichts an.</summary>
    class function Available(const AView: TAtlasProjectOptionsView; ARow, AColumn: Integer;
      ASession: TAtlasProjectOptionsSession): TArray<TAtlasProjectOptionAction>; static;
    /// <summary>True, wenn AAction unter AActions steht.</summary>
    class function Offers(const AActions: TArray<TAtlasProjectOptionAction>;
      AAction: TAtlasProjectOptionAction): Boolean; static;
    /// <summary>Aktion ausführen; AValue nur für Edit (bereits normalisiert). False, wenn sie nicht angeboten
    /// ist oder ein Schreibschritt scheitert.</summary>
    class function Apply(ASession: TAtlasProjectOptionsSession; const AView: TAtlasProjectOptionsView;
      ARow, AColumn: Integer; AAction: TAtlasProjectOptionAction; const AValue: string): Boolean; static;
  end;

implementation

/// <summary>Aktion anhängen; kein Array-Literal, das Delphi bei Aufzählungen als Menge lesen könnte.</summary>
procedure Add(var AActions: TArray<TAtlasProjectOptionAction>; AAction: TAtlasProjectOptionAction);
begin
  SetLength(AActions, Length(AActions) + 1);
  AActions[High(AActions)] := AAction;
end;

{ TAtlasProjectOptionActions }

class function TAtlasProjectOptionActions.Valid(const AView: TAtlasProjectOptionsView;
  ARow, AColumn: Integer): Boolean;
begin
  Result := (ARow >= 0) and (ARow <= High(AView.Rows)) and (AColumn >= 0) and (AColumn <= High(AView.Columns));
end;

class function TAtlasProjectOptionActions.CellAt(const AView: TAtlasProjectOptionsView; ARow, AColumn: Integer;
  out ACell: TAtlasProjectOptionCell): Boolean;
begin
  ACell := Default(TAtlasProjectOptionCell);
  Result := Valid(AView, ARow, AColumn) and (AColumn <= High(AView.Rows[ARow].Cells));
  if Result then
  begin
    ACell := AView.Rows[ARow].Cells[AColumn];
    Result := ACell.Present;
  end;
end;

class function TAtlasProjectOptionActions.Counterpart(const AView: TAtlasProjectOptionsView;
  AColumn: Integer): Integer;
var
  mIndex: Integer;
  mOwn, mOther: TAtlasProjectOptionColumn;
begin
  Result := -1;
  if (AColumn < 0) or (AColumn > High(AView.Columns)) or (AView.ProjectCount <> 2) then
  begin
    Exit;
  end;
  mOwn := AView.Columns[AColumn];
  for mIndex := 0 to High(AView.Columns) do
  begin
    mOther := AView.Columns[mIndex];
    if not SameText(mOther.Project, mOwn.Project) and (mOther.IsBase = mOwn.IsBase)
      and (mOwn.IsBase or (SameText(mOther.Config, mOwn.Config) and SameText(mOther.Platform, mOwn.Platform))) then
    begin
      Exit(mIndex);
    end;
  end;
end;

class function TAtlasProjectOptionActions.Available(const AView: TAtlasProjectOptionsView; ARow, AColumn: Integer;
  ASession: TAtlasProjectOptionsSession): TArray<TAtlasProjectOptionAction>;
var
  mCell, mOtherCell: TAtlasProjectOptionCell;
  mPresent, mOwn: Boolean;
  mSite: TAtlasProjectOptionSite;
  mOther: Integer;
begin
  Result := nil;
  if not Valid(AView, ARow, AColumn) then
  begin
    Exit;
  end;
  mSite := TAtlasProjectOptionsSession.SiteOf(AView.Columns[AColumn]);
  if (ASession <> nil) and not ASession.HasSite(mSite) then
  begin
    Exit;
  end;
  mPresent := CellAt(AView, ARow, AColumn, mCell);
  mOwn := (ASession <> nil) and ASession.IsOwn(mSite, AView.Rows[ARow].Name);
  Add(Result, TAtlasProjectOptionAction.Edit);
  // Nur ein hier eigen gesetzter Wert lässt sich auf die Basis verschieben; ein geerbter käme schon von oben.
  if mOwn and mPresent and not AView.Columns[AColumn].IsBase then
  begin
    Add(Result, TAtlasProjectOptionAction.MoveToBase);
  end;
  if mPresent then
  begin
    Add(Result, TAtlasProjectOptionAction.CopyToAll);
  end;
  if mOwn then
  begin
    Add(Result, TAtlasProjectOptionAction.ResetToInherited);
  end;
  mOther := Counterpart(AView, AColumn);
  if (mOther >= 0) and CellAt(AView, ARow, mOther, mOtherCell) then
  begin
    Add(Result, TAtlasProjectOptionAction.TakeFromOther);
  end;
end;

class function TAtlasProjectOptionActions.Offers(const AActions: TArray<TAtlasProjectOptionAction>;
  AAction: TAtlasProjectOptionAction): Boolean;
var
  mAction: TAtlasProjectOptionAction;
begin
  Result := False;
  for mAction in AActions do
  begin
    if mAction = AAction then
    begin
      Result := True;
    end;
  end;
end;

/// <summary>Wert auf jede Nicht-Basis-Spalte desselben Projekts schreiben; False, wenn einer scheitert. Die
/// Ausgangsspalte nur, wenn der Wert dort bisher geerbt ist: Ein eigener hat ihn schon, ein zweites Schreiben
/// legte nur einen überflüssigen Journaleintrag an.</summary>
function CopyToAllColumns(ASession: TAtlasProjectOptionsSession; const AView: TAtlasProjectOptionsView;
  ASource: Integer; const AProject, AOption, AValue: string): Boolean;
var
  mIndex: Integer;
  mColumn: TAtlasProjectOptionColumn;
begin
  Result := True;
  for mIndex := 0 to High(AView.Columns) do
  begin
    mColumn := AView.Columns[mIndex];
    if mColumn.IsBase or not SameText(mColumn.Project, AProject) then
    begin
      Continue;
    end;
    if (mIndex = ASource) and ASession.IsOwn(TAtlasProjectOptionsSession.SiteOf(mColumn), AOption) then
    begin
      Continue;
    end;
    if not ASession.SetValue(TAtlasProjectOptionsSession.SiteOf(mColumn), AOption, AValue) then
    begin
      Result := False;
    end;
  end;
end;

class function TAtlasProjectOptionActions.Apply(ASession: TAtlasProjectOptionsSession;
  const AView: TAtlasProjectOptionsView; ARow, AColumn: Integer; AAction: TAtlasProjectOptionAction;
  const AValue: string): Boolean;
var
  mSite: TAtlasProjectOptionSite;
  mCell, mOtherCell: TAtlasProjectOptionCell;
  mOption: string;
begin
  Result := (ASession <> nil) and Offers(Available(AView, ARow, AColumn, ASession), AAction);
  if not Result then
  begin
    Exit;
  end;
  mSite := TAtlasProjectOptionsSession.SiteOf(AView.Columns[AColumn]);
  mOption := AView.Rows[ARow].Name;
  CellAt(AView, ARow, AColumn, mCell);
  case AAction of
    TAtlasProjectOptionAction.Edit:
      // Leere Eingabe setzt '' auf der Ebene und überschreibt damit das Erbe; entfernen nur über Zurücksetzen.
      Result := ASession.SetValue(mSite, mOption, AValue);
    TAtlasProjectOptionAction.MoveToBase:
      begin
        // Erst die Basis setzen, dann hier entfernen: So bleibt der wirksame Wert der Zelle gleich.
        mSite.IsBase := True;
        mSite.Config := '';
        mSite.Platform := '';
        Result := ASession.SetValue(mSite, mOption, mCell.Value)
          and ASession.ResetValue(TAtlasProjectOptionsSession.SiteOf(AView.Columns[AColumn]), mOption);
      end;
    TAtlasProjectOptionAction.CopyToAll:
      Result := CopyToAllColumns(ASession, AView, AColumn, mSite.Project, mOption, mCell.Value);
    TAtlasProjectOptionAction.ResetToInherited:
      Result := ASession.ResetValue(mSite, mOption);
    TAtlasProjectOptionAction.TakeFromOther:
      begin
        CellAt(AView, ARow, Counterpart(AView, AColumn), mOtherCell);
        Result := ASession.SetValue(mSite, mOption, mOtherCell.Value);
      end;
  end;
end;

end.
