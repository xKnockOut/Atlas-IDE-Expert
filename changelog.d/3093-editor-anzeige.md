### Geändert

- Plugin: Gliederungsfenster, Faltungen, Ausblenden, Atlas-Spalte der Rinne und Code Lens zur Testunit heißen im Modul Atlas.IDE.Editor nach Feature und Rolle (`Atlas.IDE.Editor.<Feature>.<Rolle>.<Sache>`). Das Hosting erreicht die Logik seines Features nur über Interfaces im Contract, Menü und Befehle erreichen das Hosting nur über die Befehls-Records der Features (`TAtlasEditorFeatureActions`); die Texte dieser Features stehen in eigenen Units (#3093).
