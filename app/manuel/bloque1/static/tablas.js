// Autoría: Manuel Enrique De Ponte · Tablas del Bloque 1 con búsqueda, orden por columna y paginado.
// Se activa con el atributo data-tabla-interactiva; una columna se excluye del orden con data-no-sort.
// Las tablas grandes (hitos, anclajes cercanos y evaluaciones) lo hacen en el servidor, con SQL.
(() => {
  const setupTable = (table) => {
    const body = table.tBodies[0];
    if (!body) return;
    let rows = Array.from(body.rows).filter((row) => !row.querySelector(".vacio"));
    if (!rows.length) return;

    const controls = document.createElement("div");
    controls.className = "tabla-controles";
    const search = document.createElement("input");
    search.type = "search";
    search.placeholder = "Buscar en esta tabla";
    search.setAttribute("aria-label", "Buscar en esta tabla");
    const size = document.createElement("select");
    size.setAttribute("aria-label", "Filas por página");
    [5, 10, 20, 50].forEach((value) => {
      const option = document.createElement("option");
      option.value = value;
      option.textContent = `${value} por página`;
      size.appendChild(option);
    });
    size.value = "10";
    const pages = document.createElement("div");
    pages.className = "paginacion";
    controls.append(search, size);
    table.parentElement.insertBefore(controls, table);
    table.parentElement.appendChild(pages);

    let page = 1;
    let sortColumn = -1;
    let sortDirection = 1;
    const collator = new Intl.Collator("es", {
      numeric: true,
      sensitivity: "base",
    });
    const headers = Array.from(table.tHead.rows[0].cells);

    headers.forEach((header, index) => {
      if (header.hasAttribute("data-no-sort") || !header.textContent.trim()) return;
      header.classList.add("orden-local");
      header.tabIndex = 0;
      header.setAttribute("role", "button");
      header.setAttribute("aria-label", `Ordenar por ${header.textContent.trim()}`);
      const sort = () => {
        sortDirection = sortColumn === index ? -sortDirection : 1;
        sortColumn = index;
        headers.forEach((cell) => cell.removeAttribute("aria-sort"));
        header.setAttribute("aria-sort", sortDirection === 1 ? "ascending" : "descending");
        page = 1;
        render();
      };
      header.addEventListener("click", sort);
      header.addEventListener("keydown", (event) => {
        if (event.key === "Enter" || event.key === " ") {
          event.preventDefault();
          sort();
        }
      });
    });

    const render = () => {
      const needle = search.value.trim().toLocaleLowerCase("es");
      let visible = rows.filter((row) =>
        row.textContent.toLocaleLowerCase("es").includes(needle));
      if (sortColumn >= 0) {
        visible.sort((a, b) => sortDirection * collator.compare(
          a.cells[sortColumn].textContent.trim(),
          b.cells[sortColumn].textContent.trim(),
        ));
      }
      const pageSize = Number(size.value);
      const pageCount = Math.max(1, Math.ceil(visible.length / pageSize));
      page = Math.min(page, pageCount);
      const start = (page - 1) * pageSize;
      const shown = visible.slice(start, start + pageSize);
      body.replaceChildren(...shown);
      if (!shown.length) {
        const row = body.insertRow();
        const cell = row.insertCell();
        cell.colSpan = headers.length;
        cell.className = "vacio";
        cell.textContent = "No hay resultados para esta búsqueda.";
      }

      pages.replaceChildren();
      const summary = document.createElement("span");
      summary.textContent = visible.length
        ? `${start + 1}–${Math.min(start + pageSize, visible.length)} de ${visible.length}`
        : "0 resultados";
      pages.appendChild(summary);
      const addPageButton = (label, target, disabled) => {
        const button = document.createElement("button");
        button.type = "button";
        button.className = "pagina-local";
        button.textContent = label;
        button.disabled = disabled;
        button.addEventListener("click", () => {
          page = target;
          render();
        });
        pages.appendChild(button);
      };
      addPageButton("‹ Anterior", page - 1, page <= 1);
      addPageButton("Siguiente ›", page + 1, page >= pageCount);
    };

    search.addEventListener("input", () => {
      page = 1;
      render();
    });
    size.addEventListener("change", () => {
      page = 1;
      render();
    });
    render();
  };

  document.querySelectorAll("table[data-tabla-interactiva]").forEach(setupTable);
})();
